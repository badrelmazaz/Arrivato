#!/bin/sh
# Fails when a commit of a pull request is not signed with a key GitHub can
# verify, or carries an email address other than a GitHub no-reply address.
#
#   scripts/check-commits.sh <owner/repo> <pull request number>
#
# Needs the GitHub CLI with a token that can read the pull request.
set -eu

repo="$1"
pull="$2"

# GitHub's private addresses, and the address GitHub itself commits with.
allowed='^([0-9]+\+)?[][A-Za-z0-9._-]+@users\.noreply\.github\.com$|^noreply@github\.com$'

# Fetched first and on its own, so a failed request stops the script instead
# of looking like a pull request with nothing wrong.
commits=$(gh api --paginate "repos/$repo/pulls/$pull/commits" --jq '
  .[] | [.sha[0:7], (.commit.verification.verified | tostring), .commit.verification.reason,
         .commit.author.email, .commit.committer.email] | @tsv')
if [ -z "$commits" ]; then
  echo "GitHub listed no commits for pull request $pull of $repo." >&2
  exit 1
fi

problems=$(printf '%s\n' "$commits" |
  while IFS="$(printf '\t')" read -r sha verified reason author committer; do
    [ "$verified" = "true" ] || echo "$sha is not verified ($reason)"
    for email in "$author" "$committer"; do
      printf '%s\n' "$email" | grep -Eq "$allowed" || echo "$sha uses an email that is not a GitHub no-reply address"
    done
  done)

if [ -n "$problems" ]; then
  echo "$problems"
  echo
  echo "Every commit must be signed and use a GitHub no-reply email. See CONTRIBUTING.md."
  exit 1
fi
echo "All commits are verified and use a GitHub no-reply email."
