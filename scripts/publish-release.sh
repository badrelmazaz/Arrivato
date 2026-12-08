#!/bin/sh
# Publishes a release when the commit that just reached main is the squash of
# a release pull request ("chore(release): 🔖 vX.Y.Z"): creates the tag vX.Y.Z
# on that commit and a GitHub Release whose notes are that version's section
# of the changelog. Does nothing for any other commit.
#
# A title alone is not trusted. The commit must also carry the version in the
# Xcode project, add that version's section to CHANGELOG.md, list everything
# that is being released, and, in CI, come from the branch release/vX.Y.Z of
# this repository.
#
#   scripts/publish-release.sh            in CI, on a push to main
#   scripts/publish-release.sh --dry-run  say what would happen
#
# Needs git-cliff, and the GitHub CLI with a token that may write contents.
set -eu

dry_run=0
[ "${1:-}" = "--dry-run" ] && dry_run=1

die() {
  printf '%s\n' "$1" >&2
  exit 1
}

subject=$(git log -1 --format=%s)
tag=$(printf '%s\n' "$subject" | sed -nE 's/^chore\(release\): 🔖 (v[0-9]+\.[0-9]+\.[0-9]+)( \(#[0-9]+\))?$/\1/p')
if [ -z "$tag" ]; then
  printf '%s\n' "Not a release commit: $subject"
  exit 0
fi
version=${tag#v}
sha=$(git rev-parse HEAD)

if git rev-parse --quiet --verify "refs/tags/$tag" > /dev/null; then
  [ "$(git rev-parse "refs/tags/$tag^{commit}")" = "$sha" ] ||
    die "$tag already exists on another commit. This release commit would publish nothing: was the version worked out without the latest tags?"
  echo "$tag already exists on this commit; nothing to do."
  exit 0
fi

grep -q "\"MARKETING_VERSION\": \"$version\"" Arrivato.xcodeproj/project.xcproj ||
  die "The commit says $tag but the Xcode project does not have version $version."

git diff HEAD^ HEAD -- CHANGELOG.md | grep -q "^+## $version " ||
  die "The commit says $tag but does not add the section for $version to CHANGELOG.md."

notes=$(mktemp)
git-cliff --unreleased --tag "$tag" --strip all 2> /dev/null > "$notes" ||
  die "git-cliff failed. Run 'git-cliff --unreleased --tag $tag' to see why."

# Everything that is being released must be in the changelog of this commit.
if grep '^- ' "$notes" | grep -Fvxq -f CHANGELOG.md; then
  echo "These changes reached main after the release pull request was prepared and are not in CHANGELOG.md:" >&2
  grep '^- ' "$notes" | grep -Fvx -f CHANGELOG.md >&2
  die "Nothing was published. Prepare the release again: mise run release"
fi

printf '%s\n' "Release $tag on $(git rev-parse --short HEAD) with these notes:"
cat "$notes"

if [ "$dry_run" -eq 1 ]; then
  echo "(dry run: nothing was created)"
  exit 0
fi

# Only a pull request from this repository's own release branch may publish.
repository=${GITHUB_REPOSITORY:?"GITHUB_REPOSITORY is not set"}
source=$(gh api "repos/$repository/commits/$sha/pulls" --jq '.[0] | "\(.head.repo.full_name) \(.head.ref)"')
[ "$source" = "$repository release/$tag" ] ||
  die "This commit did not come from the branch release/$tag of $repository (it came from: ${source:-no pull request}). Nothing was published."

gh release create "$tag" --target "$sha" --title "Arrivato $version" --notes-file "$notes"
