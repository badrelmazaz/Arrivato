#!/bin/sh
# Prints a draft of the "What's New in This Version" text for App Store
# Connect: the features and fixes since the last release, as plain text.
#
#   scripts/appstore-notes.sh
#
# It is a draft. The lines are pull request titles, written for people who
# read the code; reword them for people who use the app before pasting.
# App Store Connect accepts up to 4000 characters.
#
# Run it through mise (`mise run changelog:appstore`), which provides git-cliff.
set -eu

# Only what someone using the app would notice, without Markdown and without
# the link to the pull request that cliff.toml adds to each line.
template='{% for group, commits in commits | group_by(attribute="group") -%}
{% set name = group | striptags | trim -%}
{% if name is containing("Breaking") or name is containing("New") or name is containing("Fixed") or name is containing("Faster") -%}
{% for commit in commits -%}
• {{ commit.message | split(pat="\n") | first | split(pat=" ([#") | first | trim | upper_first }}
{% endfor -%}
{% endif -%}
{% endfor -%}'

notes=$(git-cliff --unreleased --strip all --body "$template" 2> /dev/null) || {
  echo "git-cliff failed. Run 'git-cliff --unreleased' to see why." >&2
  exit 1
}

if [ -z "$notes" ]; then
  echo "Nothing to announce: no feature or fix has reached main since the last release."
  exit 0
fi

printf '%s\n' "$notes"
length=$(printf '%s' "$notes" | wc -m | tr -d ' ')
printf '\n(%s of 4000 characters. A draft: reword it for people who use the app.)\n' "$length" >&2
