#!/bin/sh
# Local stand-in for the branch rules GitHub only enforces on public
# repositories. Run by the pre-push git hook, which passes one line per ref
# on standard input: <local ref> <local sha> <remote ref> <remote sha>.
#
# Refuses:
#   - a direct push to main (changes reach main through pull requests);
#   - commits that are not signed;
#   - commits whose author or committer email is not a GitHub no-reply address.
#
# In an emergency, skip the checks for one push:
#   ARRIVATO_SKIP_PUSH_CHECKS=1 git push ...
set -eu

if [ "${ARRIVATO_SKIP_PUSH_CHECKS:-0}" = "1" ]; then
  echo "Push checks skipped (ARRIVATO_SKIP_PUSH_CHECKS=1)."
  exit 0
fi

allowed='^([0-9]+\+)?[][A-Za-z0-9._-]+@users\.noreply\.github\.com$|^noreply@github\.com$'
zero=0000000000000000000000000000000000000000
failed=0

# The fourth field, the remote's commit, is not needed.
while read -r local_ref local_sha remote_ref _; do
  # Deleting a remote branch pushes no commits.
  [ "$local_sha" = "$zero" ] && continue

  if [ "$remote_ref" = "refs/heads/main" ]; then
    echo "Refusing to push to main. Push a branch and open a pull request instead."
    failed=1
    continue
  fi

  # Only commits no remote branch has yet. Commits already on GitHub, such
  # as a squash merge picked up by a rebase, were checked when they got there.
  commits=$(git rev-list "$local_sha" --not --remotes)

  for commit in $commits; do
    short=$(git rev-parse --short "$commit")
    # Looks for the signature itself. Asking git to verify it would need the
    # signer's key on this machine, which a fresh clone does not have; GitHub
    # does the verifying.
    if ! git cat-file commit "$commit" | sed '/^$/q' | grep -q '^gpgsig'; then
      echo "$short ($local_ref) is not signed. Sign it: git commit --amend --no-edit -S"
      failed=1
    fi
    for email in "$(git log -1 --format=%ae "$commit")" "$(git log -1 --format=%ce "$commit")"; do
      if ! printf '%s\n' "$email" | grep -Eq "$allowed"; then
        echo "$short ($local_ref) uses an email that is not a GitHub no-reply address."
        echo "  Set it for this repository: git config user.email <id>+<login>@users.noreply.github.com"
        failed=1
      fi
    done
  done
done

if [ "$failed" -ne 0 ]; then
  echo
  echo "Push refused. See CONTRIBUTING.md. Emergency override: ARRIVATO_SKIP_PUSH_CHECKS=1 git push ..."
fi
exit "$failed"
