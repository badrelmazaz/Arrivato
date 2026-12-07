#!/bin/sh
# Publishes a release when the commit that just reached main is a release
# commit ("chore(release): 🔖 vX.Y.Z"): creates the tag vX.Y.Z on that commit
# and a GitHub Release whose notes are that version's section of the
# changelog. Does nothing for any other commit.
#
#   scripts/publish-release.sh            in CI, on a push to main
#   scripts/publish-release.sh --dry-run  say what would happen
#
# Needs git-cliff, and the GitHub CLI with a token that may write contents.
set -eu

dry_run=0
[ "${1:-}" = "--dry-run" ] && dry_run=1

subject=$(git log -1 --format=%s)
tag=$(printf '%s\n' "$subject" | sed -nE 's/^chore\(release\): 🔖 (v[0-9]+\.[0-9]+\.[0-9]+)( \(#[0-9]+\))?$/\1/p')
if [ -z "$tag" ]; then
  echo "Not a release commit: $subject"
  exit 0
fi
version=${tag#v}

# The commit must really carry that version, or the tag would lie.
if ! grep -q "\"MARKETING_VERSION\": \"$version\"" Arrivato.xcodeproj/project.xcproj; then
  echo "The commit says $tag but the Xcode project does not have version $version." >&2
  exit 1
fi
if git rev-parse --quiet --verify "refs/tags/$tag" > /dev/null; then
  echo "$tag already exists; nothing to do."
  exit 0
fi

notes=$(mktemp)
git-cliff --unreleased --tag "$tag" --strip all 2>/dev/null > "$notes"
echo "Release $tag on $(git rev-parse --short HEAD) with these notes:"
cat "$notes"

if [ "$dry_run" -eq 1 ]; then
  echo "(dry run: nothing was created)"
  exit 0
fi
gh release create "$tag" --target "$(git rev-parse HEAD)" --title "Arrivato $version" --notes-file "$notes"
