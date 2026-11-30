#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'HELP'
Usage: tools/package.sh TARGET [options]

Targets: macos-arm64, linux-arm64, linux-x86_64, freebsd-arm64,
         freebsd-x86_64, windows-amd64

  --version VERSION  Archive version (default: git describe)
  --output-dir DIR   Archive destination (default: repository dist/)
  --sysroot DIR      Target SDK (Windows defaults to MINGW_PREFIX)
  --cc COMMAND       C compiler (Windows defaults to clang)
  --linker COMMAND   Linker for Linux and FreeBSD
  --notices DIR      Additional native dependency notices to include
  --system-libs      Use installed desktop libraries on Linux or FreeBSD
  -h, --help         Show this help
HELP
}

fail() {
	printf 'package: %s\n' "$*" >&2
	exit 1
}

need() {
	command -v "$1" >/dev/null || fail "$1 is required"
}

if [[ ${1:-} == -h || ${1:-} == --help ]]; then
	usage
	exit 0
fi
[[ $# -gt 0 ]] || { usage >&2; exit 1; }

target=$1
shift
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
output=$root/dist
version=
sysroot=
cc=
linker=
notices=
system_libs=false
while [[ $# -gt 0 ]]; do
	case $1 in
		--version|--output-dir|--sysroot|--cc|--linker|--notices)
			[[ -n ${2:-} ]] || fail "$1 requires a value"
			case $1 in
				--version) version=$2 ;;
				--output-dir) output=$2 ;;
				--sysroot) sysroot=$2 ;;
				--cc) cc=$2 ;;
				--linker) linker=$2 ;;
				--notices) notices=$2 ;;
			esac
			shift 2 ;;
		--system-libs) system_libs=true; shift ;;
		*) fail "unknown option $1" ;;
	esac
done

extension=tar.gz
suffix=
variant=
case $target in
	macos-arm64) triple=darwin/arm64 ;;
	linux-arm64) triple=aarch64-unknown-linux-musl ;;
	linux-x86_64) triple=x86_64-unknown-linux-musl ;;
	freebsd-arm64) triple=freebsd/arm64 ;;
	freebsd-x86_64) triple=freebsd/x86_64 ;;
	windows-amd64)
		triple=windows/amd64
		extension=zip
		suffix=.exe
		sysroot=${sysroot:-${MINGW_PREFIX:-}}
		[[ -n $sysroot ]] || fail 'set MINGW_PREFIX or pass --sysroot for MSYS2 UCRT64'
		cc=${cc:-clang}
		;;
	*) fail "unsupported target $target" ;;
esac
if $system_libs; then
	case $target in
		linux-*|freebsd-*) variant=-system-libs ;;
		*) fail '--system-libs applies to Linux and FreeBSD' ;;
	esac
fi

need mehc
if [[ -z $version ]]; then
	version=$(git -C "$root" describe --tags --always --dirty)
fi
[[ $version =~ ^[[:alnum:]][[:alnum:]._-]*$ ]] || fail "invalid version $version"
if [[ -n $cc ]]; then
	cc=$(command -v "$cc") || fail 'C compiler not found'
fi
if [[ -n $sysroot ]]; then
	sysroot=$(cd -- "$sysroot" && pwd -P) || fail 'target SDK not found'
fi
if [[ -n $notices ]]; then
	notices=$(cd -- "$notices" && pwd -P) || fail 'native dependency notices directory not found'
fi
mkdir -p -- "$output"
output=$(cd -- "$output" && pwd -P)
work=$(mktemp -d "$output/.package.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

compiler_path() {
	if [[ $target == windows-amd64 ]] && command -v cygpath >/dev/null; then
		cygpath -am "$1"
	else
		printf '%s\n' "$1"
	fi
}

windows_import_libraries() {
	local imports=$work/imports library resource builtins
	mkdir -- "$imports"
	for library in SDL3 cairo fluidsynth; do
		cp -- "$sysroot/lib/lib$library.dll.a" "$imports/$library.lib"
	done
	for library in ucrtbase mingwex; do
		cp -- "$sysroot/lib/lib$library.a" "$imports/$library.lib"
	done
	resource=$("$cc" -print-resource-dir)
	if command -v cygpath >/dev/null; then
		resource=$(cygpath -u "$resource")
	fi
	builtins=$resource/lib/windows/libclang_rt.builtins-x86_64.a
	if [[ ! -f $builtins ]]; then
		local candidates=("$sysroot"/lib/clang/*/lib/windows/libclang_rt.builtins-x86_64.a)
		[[ ${#candidates[@]} == 1 && -f ${candidates[0]} ]] ||
			fail 'install compiler-rt in the target SDK or use its matching Clang'
		builtins=${candidates[0]}
	fi
	cp -- "$builtins" "$imports/clang_rt.lib"
	export LIB
	LIB=$(compiler_path "$imports")
	export CCC_OVERRIDE_OPTIONS='#x--target=x86_64-unknown-windows-msvc +--target=x86_64-w64-windows-gnu +-D_UCRT'
}

stage_windows_dlls() {
	local image=$1 destination=$2 imports dll name candidate
	imports=$(llvm-objdump -p "$image") || fail "cannot read PE imports from $image"
	while IFS= read -r dll; do
		name=$(printf '%s' "$dll" | tr '[:upper:]' '[:lower:]')
		[[ -f $destination/$name ]] && continue
		case $name in
			api-ms-win-*.dll|ext-ms-win-*.dll|advapi32.dll|bcrypt.dll|dsound.dll|dwrite.dll|gdi32.dll|imm32.dll|kernel32.dll|msimg32.dll|ntdll.dll|ole32.dll|oleaut32.dll|rpcrt4.dll|setupapi.dll|shell32.dll|shlwapi.dll|ucrtbase.dll|user32.dll|usp10.dll|version.dll|winmm.dll|ws2_32.dll)
				continue ;;
		esac
		candidate=$(find "$sysroot/bin" -maxdepth 1 -iname "$name" -type f -print)
		[[ -f $candidate ]] || fail "cannot find imported DLL $dll in the target SDK"
		cp -- "$candidate" "$destination/$name"
		stage_windows_dlls "$destination/$name" "$destination"
	done < <(awk '/DLL Name:/ {print $NF}' <<< "$imports")
}

prepare_static_elf() {
	local pkg_config=${PKG_CONFIG:-pkg-config} package libdir cflags libs
	local packages=(sdl3 cairo fluidsynth)
	local archives=(libSDL3.a libcairo.a libfluidsynth.a)
	local missing=() i
	need "$pkg_config"
	cc=$(command -v "${cc:-${CC:-clang}}") || fail 'C compiler not found'
	if [[ -n $sysroot ]]; then
		export PKG_CONFIG_SYSROOT_DIR=$sysroot
		export PKG_CONFIG_LIBDIR=${PKG_CONFIG_LIBDIR:-$sysroot/usr/lib/pkgconfig:$sysroot/usr/share/pkgconfig:$sysroot/usr/local/libdata/pkgconfig:$sysroot/usr/local/lib/pkgconfig}
		unset PKG_CONFIG_PATH
	fi
	for i in "${!packages[@]}"; do
		package=${packages[i]}
		libdir=$("$pkg_config" --variable=libdir "$package") || libdir=
		if [[ -n $sysroot && $libdir == /* && $libdir != "$sysroot" && $libdir != "$sysroot/"* ]]; then
			libdir=$sysroot$libdir
		fi
		if [[ -z $libdir || ! -f $libdir/${archives[i]} ]]; then
			missing+=("${archives[i]}")
		fi
	done
	if (( ${#missing[@]} != 0 )); then
		fail "static SDK needs ${missing[*]} and their pkg-config files; use --system-libs for shared desktop libraries"
	fi
	cflags=$("$pkg_config" --static --cflags "${packages[@]}") ||
		fail 'cannot resolve C flags for the static SDK'
	libs=$("$pkg_config" --static --libs "${packages[@]}") ||
		fail 'cannot resolve linker flags for the static SDK dependencies'

	# Clang and GCC read the escaped paths emitted by pkg-config from response files.
	export MEHDOOM_STATIC_CC=$cc MEHDOOM_STATIC_CFLAGS=$work/cflags.rsp MEHDOOM_STATIC_LIBS=$work/libs.rsp
	printf '%s\n' "$cflags" > "$MEHDOOM_STATIC_CFLAGS"
	printf '%s\n' "$libs" > "$MEHDOOM_STATIC_LIBS"
	# Meh recognises target-prefixed cross drivers by their executable name.
	mkdir -- "$work/driver"
	cc=$work/driver/${cc##*/}
	cat > "$cc" <<'DRIVER'
#!/usr/bin/env bash
for arg in "$@"; do
	case $arg in
		-static) exec "$MEHDOOM_STATIC_CC" "$@" "@$MEHDOOM_STATIC_LIBS" ;;
	esac
done
for arg in "$@"; do
	case $arg in
		*.c) exec "$MEHDOOM_STATIC_CC" "$@" "@$MEHDOOM_STATIC_CFLAGS" ;;
	esac
done
exec "$MEHDOOM_STATIC_CC" "$@"
DRIVER
	chmod +x "$cc"
}

build_flags=(--override --target "$triple" --static-runtime --static-stdlib)
readelf=
case $target in
	macos-*)
		build_flags+=(--macos-version 26.0)
		;;
	windows-*)
		need llvm-objdump
		need zip
		[[ -d $sysroot/bin ]] || fail 'the UCRT64 SDK needs its bin directory'
		notices=${notices:-$sysroot/share/licenses}
		[[ -d $notices ]] || fail 'supply the DLL notices with --notices'
		windows_import_libraries
		;;
	linux-*|freebsd-*)
		if ! $system_libs; then
			build_flags+=(--static)
			readelf=$(command -v llvm-readelf || command -v readelf) ||
				fail 'llvm-readelf or readelf is required to verify static executables'
			prepare_static_elf
		fi
		;;
esac
if [[ $target == freebsd-* && -n $sysroot ]]; then
	export C_INCLUDE_PATH="$sysroot/usr/local/include${C_INCLUDE_PATH:+:$C_INCLUDE_PATH}"
	export LIBRARY_PATH="$sysroot/usr/local/lib${LIBRARY_PATH:+:$LIBRARY_PATH}"
fi
if [[ -n $sysroot ]]; then
	build_flags+=(--sysroot "$(compiler_path "$sysroot")")
fi
if [[ -n $cc ]]; then
	build_flags+=(--cc "$(compiler_path "$cc")")
fi
if [[ -n $linker ]]; then
	build_flags+=(--linker "$linker")
fi

package_application() {
	local project=$1 executable=$2 product=$3 name stage binary elf
	name=$product-$version-$target$variant
	stage=$work/$name
	binary=$work/$executable$suffix
	mehc build "${build_flags[@]}" --output "$(compiler_path "$binary")" "$project"
	[[ -f $binary ]] || fail "build produced no $executable$suffix"
	if [[ -n $readelf ]]; then
		elf=$("$readelf" -l -d "$binary")
		if [[ $elf == *INTERP* || $elf == *NEEDED* ]]; then
			fail "$executable has dynamic ELF dependencies"
		fi
	fi

	mkdir -p -- "$stage/docs"
	cp -- "$binary" "$stage/"
	cp -- README.md LICENSE NOTICE.md "$stage/"
	cp -- docs/{building,development,playing,verification}.md "$stage/docs/"
	cp -R -- third-party "$stage/"
	mkdir -- "$stage/third-party/canvaspng"
	cp -- canvaspng/LICENSE "$stage/third-party/canvaspng/"
	if [[ -n $notices ]]; then
		mkdir -- "$stage/third-party/native"
		cp -R -- "$notices/." "$stage/third-party/native/"
	fi

	if [[ $extension == zip ]]; then
		stage_windows_dlls "$stage/$executable$suffix" "$stage"
		(cd -- "$work" && zip -q -r "$name.zip" "$name")
	else
		tar -czf "$work/$name.tar.gz" -C "$work" "$name"
	fi
}

cd -- "$root"
package_application game doom mehdoom
package_application viewer wadinspect wadinspect
for package in "$work"/*."$extension"; do
	mv -f -- "$package" "$output/"
	printf '%s\n' "$output/${package##*/}"
done
