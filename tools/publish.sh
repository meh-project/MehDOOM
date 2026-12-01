#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'HELP'
Usage: tools/publish.sh [options] [TAG]

Publish dist/ release archives for TAG (default: latest git tag) to GitHub
using mehlease, generating release notes from the commits since the previous
tag.

Options:
  -t, --tag TAG       Target git tag (default: latest tag)
  -r, --repo REPO     GitHub owner/repo (defaults to origin remote)
  -d, --dir DIR       Artifacts directory relative to repo (default: dist)
  --title TITLE       Release title (default: TAG)
  --publish           Publish immediately instead of creating a draft
  --draft             Create or keep release as a draft (default)
  --prerelease        Mark release as a prerelease
  --no-checksums      Skip generating checksums-<tag>.txt
  --dry-run           Preview matched files and actions without modifying GitHub
  --print-notes       Print generated release notes to stdout and exit
  -y, --yes           Skip confirmation prompts
  -h, --help          Show this help
HELP
}

fail() {
	printf 'publish: %s\n' "$*" >&2
	exit 1
}

need() {
	command -v "$1" >/dev/null || fail "$1 is required"
}

root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
tag=
repo=
dir=dist
title=
publish_flag=
prerelease=false
no_checksums=false
dry_run=false
print_notes=false
yes=false

while [[ $# -gt 0 ]]; do
	case $1 in
		-t|--tag|-r|--repo|-d|--dir|--title)
			[[ -n ${2:-} ]] || fail "$1 requires a value"
			case $1 in
				-t|--tag) tag=$2 ;;
				-r|--repo) repo=$2 ;;
				-d|--dir) dir=$2 ;;
				--title) title=$2 ;;
			esac
			shift 2 ;;
		--publish) publish_flag=--publish; shift ;;
		--draft) publish_flag=--draft; shift ;;
		--prerelease) prerelease=true; shift ;;
		--no-checksums) no_checksums=true; shift ;;
		--dry-run) dry_run=true; shift ;;
		--print-notes) print_notes=true; shift ;;
		-y|--yes|-f|--force) yes=true; shift ;;
		-h|--help) usage; exit 0 ;;
		-*) fail "unknown option $1" ;;
		*)
			[[ -z $tag ]] || fail "unexpected argument $1"
			tag=$1
			shift ;;
	esac
done

need git
if [[ -z $tag ]]; then
	tag=$(git -C "$root" describe --tags --abbrev=0 2>/dev/null) ||
		fail 'no git tags found; pass --tag TAG'
fi
git -C "$root" rev-parse --verify "refs/tags/$tag" >/dev/null 2>&1 ||
	fail "git tag $tag does not exist"

prev_tag=$(git -C "$root" describe --tags --abbrev=0 "${tag}^" 2>/dev/null || true)
if [[ -n $prev_tag ]]; then
	range="$prev_tag..$tag"
	heading="## Changes since $prev_tag"
else
	range="$tag"
	heading="## Changes"
fi

commits=$(git -C "$root" log --no-merges --pretty=format:'- %s (%h)' "$range")
if [[ -z $commits ]]; then
	commits=$(git -C "$root" log --pretty=format:'- %s (%h)' "$range")
fi
if [[ -z $commits ]]; then
	commits='- Maintenance release.'
fi

notes_file=$(mktemp "${TMPDIR:-/tmp}/mehdoom-release-notes.XXXXXX")
trap 'rm -f -- "$notes_file"' EXIT
{
	printf '%s\n\n' "$heading"
	printf '%s\n' "$commits"
} > "$notes_file"

if $print_notes; then
	cat -- "$notes_file"
	exit 0
fi

need mehlease

args=(-t "$tag" -d "$dir" --notes-file "$notes_file")
if [[ -n $repo ]]; then
	args+=(-r "$repo")
fi
if [[ -n $title ]]; then
	args+=(--title "$title")
fi
if [[ -n $publish_flag ]]; then
	args+=("$publish_flag")
fi
if $prerelease; then
	args+=(--prerelease)
fi
if $no_checksums; then
	args+=(--no-checksums)
fi
if $dry_run; then
	args+=(--dry-run)
fi
if $yes; then
	args+=(-y)
fi

cd -- "$root"
exec mehlease "${args[@]}"
