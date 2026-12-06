#!/bin/sh
# Applies the repository protection that GitHub only offers on public
# repositories (or with a paid plan): the rulesets in .github/rulesets,
# secret scanning with push protection, private vulnerability reporting and
# auto-merge. Safe to run again; existing rulesets are updated by name.
#
# Not covered here, to add by hand once public (see CONTRIBUTING.md): CodeQL
# for Swift, the OpenSSF Scorecard workflow, and zizmor results in the
# Security tab.
#
# Needs the GitHub CLI, signed in as the repository owner:
#   sh scripts/apply-github-protection.sh
set -eu

repo="${1:-badrelmazaz/Arrivato}"
cd "$(dirname "$0")/.."

for file in .github/rulesets/*.json; do
  name=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["name"])' "$file")
  id=$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$name\") | .id")
  if [ -n "$id" ]; then
    gh api -X PUT "repos/$repo/rulesets/$id" --input "$file" --jq '"updated ruleset: \(.name)"'
  else
    gh api -X POST "repos/$repo/rulesets" --input "$file" --jq '"created ruleset: \(.name)"'
  fi
done

gh api -X PATCH "repos/$repo" --input - --jq '"secret scanning: \(.security_and_analysis.secret_scanning.status), push protection: \(.security_and_analysis.secret_scanning_push_protection.status)"' <<'JSON'
{"security_and_analysis": {"secret_scanning": {"status": "enabled"}, "secret_scanning_push_protection": {"status": "enabled"}}}
JSON

gh api -X PUT "repos/$repo/private-vulnerability-reporting" && echo "private vulnerability reporting: enabled"
gh api -X PATCH "repos/$repo" -F allow_auto_merge=true --jq '"auto-merge allowed: \(.allow_auto_merge)"'

# Workflows from first-time and outside contributors wait for approval.
gh api -X PUT "repos/$repo/actions/permissions/fork-pr-contributor-approval" \
  -f approval_policy=all_external_contributors && echo "fork pull request approval: all outside contributors"
