#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'HELP'
Usage: tools/package-all.sh [options]

Build release archives in dist/ for all supported platforms whose SDKs are
available:
  macos-arm64, linux-arm64, linux-x86_64, freebsd-arm64, freebsd-x86_64,
  windows-amd64

Environment variables for cross-target SDKs:
  MEHDOOM_LINUX_ARM64_SYSROOT     Static musl SDK for linux-arm64
  MEHDOOM_LINUX_X86_64_SYSROOT    Static musl SDK for linux-x86_64
  MEHDOOM_FREEBSD_ARM64_SYSROOT   Static FreeBSD SDK for freebsd-arm64
  MEHDOOM_FREEBSD_X86_64_SYSROOT  Static FreeBSD SDK for freebsd-x86_64
  MEHDOOM_WINDOWS_AMD64_SYSROOT   MSYS2 UCRT64 SDK for windows-amd64
                                  (falls back to MINGW_PREFIX)
  MEHDOOM_LINKER                  Linker for Linux and FreeBSD (default: ld.lld
                                  if found on PATH)

Options:
  --version VERSION  Archive version (default: git describe)
  --output-dir DIR   Archive destination (default: repository dist/)
  --targets LIST     Comma-separated subset of targets to build
  --linker COMMAND   Linker for Linux and FreeBSD
  --system-libs      Use installed desktop libraries on Linux or FreeBSD
  --strict           Fail instead of skipping targets without an SDK
  -h, --help         Show this help
HELP
}

fail() {
	printf 'package-all: %s\n' "$*" >&2
	exit 1
}

root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
package_sh=$root/tools/package.sh
version=
output=$root/dist
targets=
linker=${MEHDOOM_LINKER:-}
system_libs=false
strict=false

while [[ $# -gt 0 ]]; do
	case $1 in
		--version|--output-dir|--targets|--linker)
			[[ -n ${2:-} ]] || fail "$1 requires a value"
			case $1 in
				--version) version=$2 ;;
				--output-dir) output=$2 ;;
				--targets) targets=$2 ;;
				--linker) linker=$2 ;;
			esac
			shift 2 ;;
		--system-libs) system_libs=true; shift ;;
		--strict) strict=true; shift ;;
		-h|--help) usage; exit 0 ;;
		*) fail "unknown option $1" ;;
	esac
done

all_targets=(
	macos-arm64
	linux-arm64
	linux-x86_64
	freebsd-arm64
	freebsd-x86_64
	windows-amd64
)

selected=()
if [[ -n $targets ]]; then
	IFS=',' read -r -a selected <<< "$targets"
else
	selected=("${all_targets[@]}")
fi

if [[ -z $linker ]] && command -v ld.lld >/dev/null; then
	linker=ld.lld
fi

host_os=$(uname -s)
host_arch=$(uname -m)
built=0
skipped=()

for target in "${selected[@]}"; do
	args=("$target" --output-dir "$output")
	if [[ -n $version ]]; then
		args+=(--version "$version")
	fi

	sysroot=
	can_build=true
	skip_reason=

	case $target in
		macos-arm64)
			if [[ $host_os != Darwin || $host_arch != arm64 ]]; then
				can_build=false
				skip_reason="requires Darwin arm64 host"
			fi
			;;
		linux-arm64)
			sysroot=${MEHDOOM_LINUX_ARM64_SYSROOT:-}
			if [[ -z $sysroot && ( $host_os != Linux || $host_arch != aarch64 ) ]]; then
				can_build=false
				skip_reason="set MEHDOOM_LINUX_ARM64_SYSROOT"
			fi
			;;
		linux-x86_64)
			sysroot=${MEHDOOM_LINUX_X86_64_SYSROOT:-}
			if [[ -z $sysroot && ( $host_os != Linux || $host_arch != x86_64 ) ]]; then
				can_build=false
				skip_reason="set MEHDOOM_LINUX_X86_64_SYSROOT"
			fi
			;;
		freebsd-arm64)
			sysroot=${MEHDOOM_FREEBSD_ARM64_SYSROOT:-}
			if [[ -z $sysroot && ( $host_os != FreeBSD || $host_arch != arm64 ) ]]; then
				can_build=false
				skip_reason="set MEHDOOM_FREEBSD_ARM64_SYSROOT"
			fi
			;;
		freebsd-x86_64)
			sysroot=${MEHDOOM_FREEBSD_X86_64_SYSROOT:-}
			if [[ -z $sysroot && ( $host_os != FreeBSD || ( $host_arch != amd64 && $host_arch != x86_64 ) ) ]]; then
				can_build=false
				skip_reason="set MEHDOOM_FREEBSD_X86_64_SYSROOT"
			fi
			;;
		windows-amd64)
			sysroot=${MEHDOOM_WINDOWS_AMD64_SYSROOT:-${MINGW_PREFIX:-}}
			if [[ -z $sysroot ]]; then
				can_build=false
				skip_reason="set MEHDOOM_WINDOWS_AMD64_SYSROOT or MINGW_PREFIX"
			fi
			;;
		*)
			fail "unsupported target $target"
			;;
	esac

	if ! $can_build; then
		if $strict; then
			fail "cannot build $target ($skip_reason)"
		fi
		printf 'skip: %s (%s)\n' "$target" "$skip_reason" >&2
		skipped+=("$target")
		continue
	fi

	if [[ -n $sysroot ]]; then
		args+=(--sysroot "$sysroot")
	fi
	case $target in
		linux-*|freebsd-*)
			if [[ -n $linker ]]; then
				args+=(--linker "$linker")
			fi
			if $system_libs; then
				args+=(--system-libs)
			fi
			;;
	esac

	printf 'package: %s\n' "$target"
	"$package_sh" "${args[@]}"
	built=$((built + 1))
done

if (( built == 0 )); then
	fail 'no target archives were built'
fi

printf 'built %d target(s) into %s\n' "$built" "$output"
if (( ${#skipped[@]} > 0 )); then
	printf 'skipped %d target(s): %s\n' "${#skipped[@]}" "${skipped[*]}" >&2
fi
