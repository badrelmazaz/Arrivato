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
  printf '%s\n' "$1" >&2
  exit 1
}

# Release tags are created on GitHub, so this clone only has them once they
# are fetched. Without them the version would be worked out from old tags.
git fetch --quiet --tags origin main || die "Could not reach GitHub to fetch main and the release tags."

last=$(git describe --tags --abbrev=0 --match 'v[0-9]*' origin/main 2> /dev/null || true)
next=$(git-cliff --bumped-version 2> /dev/null) ||
  die "git-cliff failed. Run 'git-cliff --bumped-version' to see why."
[ -n "$next" ] || die "git-cliff could not work out the next version."
version=${next#v}

if [ "$next" = "$last" ]; then
  echo "Nothing to release: no feature or fix has reached main since $last."
  exit 0
fi

notes=$(git-cliff --unreleased --tag "$next" --strip all 2> /dev/null) ||
  die "git-cliff failed. Run 'git-cliff --unreleased' to see why."

echo "Last release: ${last:-none}"
echo "Next release: $next"
printf '%s\n\n' "$notes"

[ "$dry_run" -eq 0 ] || exit 0

[ -z "$(git status --porcelain)" ] || die "There are uncommitted changes. Commit or put them aside first."
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] ||
  die "Run this on main, up to date with GitHub: git switch main && git pull"

branch="release/$next"
if git rev-parse --quiet --verify "refs/heads/$branch" > /dev/null ||
  git ls-remote --exit-code --heads origin "$branch" > /dev/null 2>&1; then
  die "The branch $branch already exists, from an earlier try. Delete it here (git branch -D $branch) and on GitHub (git push origin --delete $branch), then run this again."
fi
git switch --quiet --create "$branch"

# Every target carries the version, so the app and its tests agree.
targets=$(xcrun xcodeproj target list --project Arrivato.xcodeproj | awk 'NR > 1 && NF { print $1 }')
[ -n "$targets" ] || die "Could not list the targets of the Xcode project."
for target in $targets; do
  xcrun xcodeproj setting set --project Arrivato.xcodeproj --target "$target" MARKETING_VERSION "$version" > /dev/null
done
xcrun xcprojformatter --update Arrivato.xcodeproj > /dev/null
grep -q "\"MARKETING_VERSION\": \"$version\"" Arrivato.xcodeproj/project.xcproj ||
  die "The version was not written to the Xcode project."

git-cliff --tag "$next" --output CHANGELOG.md 2> /dev/null || die "git-cliff could not write CHANGELOG.md."

title="chore(release): 🔖 $next"
git add Arrivato.xcodeproj CHANGELOG.md
git commit --quiet --gpg-sign --message "$title"
git push --quiet --set-upstream origin "$branch"

body="## What changes

Version $version: the version number in the Xcode project and CHANGELOG.md.

## Why

To release what has reached main since ${last:-the start}.

## How it was checked

Prepared by \`mise run release\`. Merging this publishes $next with these notes:
$notes

Merge nothing else into main before this one: the release would then contain
a change that its changelog does not list, and publishing stops.

## Privacy

No change to the app."

if ! gh pr create --base main --head "$branch" --title "$title" --body "$body"; then
  die "The branch $branch is pushed, but the pull request could not be opened. Open it on GitHub from that branch with the title: $title"
fi
