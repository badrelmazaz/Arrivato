#!/bin/sh
# Prepares a release: works out the next version from the commits on main,
# writes it into the Xcode project, regenerates CHANGELOG.md and opens the
# release pull request. Merging that pull request publishes the release
# (see .github/workflows/release.yml).
#
#   scripts/release.sh            do it
#   scripts/release.sh --dry-run  only show the version and the notes
#
# Run it through mise (`mise run release`), which provides git-cliff.
set -eu

dry_run=0
[ "${1:-}" = "--dry-run" ] && dry_run=1

die() {
  echo "$1" >&2
  exit 1
}

last=$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true)
next=$(git-cliff --bumped-version 2>/dev/null)
[ -n "$next" ] || die "git-cliff could not work out the next version."
version=${next#v}

if [ "$next" = "$last" ]; then
  echo "Nothing to release: no feature or fix has reached main since $last."
  exit 0
fi

echo "Last release: ${last:-none}"
echo "Next release: $next"
echo
git-cliff --unreleased --tag "$next" --strip all 2>/dev/null
echo

[ "$dry_run" -eq 0 ] || exit 0

[ -z "$(git status --porcelain)" ] || die "There are uncommitted changes. Commit or put them aside first."
git fetch --quiet origin main
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] ||
  die "Run this on main, up to date with GitHub: git switch main && git pull"

branch="release/$next"
git switch --quiet --create "$branch"

# Every target carries the version, so the app and its tests agree.
xcrun xcodeproj target list --project Arrivato.xcodeproj | awk 'NR > 1 && NF { print $1 }' |
  while read -r target; do
    xcrun xcodeproj setting set --project Arrivato.xcodeproj --target "$target" MARKETING_VERSION "$version" > /dev/null
  done
xcrun xcprojformatter --update Arrivato.xcodeproj > /dev/null

git-cliff --tag "$next" --output CHANGELOG.md 2>/dev/null

title="chore(release): 🔖 $next"
git add Arrivato.xcodeproj CHANGELOG.md
git commit --quiet --message "$title"
git push --quiet --set-upstream origin "$branch"

notes=$(git-cliff --unreleased --tag "$next" --strip all 2>/dev/null)
gh pr create --base main --head "$branch" --title "$title" --body "## What changes

Version $version: the version number in the Xcode project and CHANGELOG.md.

## Why

To release what has reached main since ${last:-the start}.

## How it was checked

Prepared by \`mise run release\`. Merging this publishes $next with these notes:
$notes

## Privacy

No change to the app."
