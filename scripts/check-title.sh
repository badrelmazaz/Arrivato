#!/bin/sh
# Checks a pull request title or the first line of a commit message:
#
#   type(scope): emoji description
#
# The part before the colon is Conventional Commits (https://www.conventionalcommits.org),
# which the changelog and the version number are worked out from. The emoji
# after it is a gitmoji (https://gitmoji.dev) and is there for people.
#
#   scripts/check-title.sh "feat(search): ✨ find stops by name"
#   scripts/check-title.sh --emoji-optional "chore(deps): Bump actions"
set -eu

emoji_required=1
if [ "${1:-}" = "--emoji-optional" ]; then
  emoji_required=0
  shift
fi
title=${1:?"usage: check-title.sh [--emoji-optional] <title>"}

types='build|chore|ci|docs|feat|fix|perf|refactor|revert|style|test'

fail() {
  printf '%s\n' "Not accepted: $title" "$1" >&2
  cat >&2 <<'HELP'

Write it as:  type(scope): emoji description     (the scope is optional)

  feat      ✨  something new for the person using the app
  fix       🐛  a bug fix          ♿️  accessibility    🔒️  security
  perf      ⚡️  faster or lighter
  docs      📝  documentation
  style     🎨  formatting only     💄  how a screen looks
  refactor  ♻️  same behaviour, better code    🔥  code removed
  test      ✅  tests
  build ci  👷  build and CI    📦️  packages and compiled files
  chore     🔧  tooling and settings    ⬆️  dependencies    🔖  a release
  revert    ⏪️  undo an earlier change
  any type  💥  with "!" before the colon, for a breaking change

Example:  fix(alerts): 🐛 stop repeating after Got it
HELP
  exit 1
}

if ! printf '%s\n' "$title" | grep -Eq "^($types)(\([a-z0-9._/-]+\))?!?: [^ ].*[^ .]$"; then
  fail "It must start with a type and a colon, and must not end with a full stop."
fi

rest=${title#*: }
case "$rest" in
  # Each emoji with and without its invisible "show as emoji" mark.
  "✨ "* | "🐛 "* | "♿️ "* | "♿ "* | "🔒️ "* | "🔒 "* | "⚡️ "* | "⚡ "* | "📝 "* | "🎨 "* | "💄 "* | \
    "♻️ "* | "♻ "* | "🔥 "* | "✅ "* | "👷 "* | "📦️ "* | "📦 "* | "🔧 "* | "⬆️ "* | "⬆ "* | "🔖 "* | "⏪️ "* | "⏪ "* | "💥 "*) ;;
  *)
    [ "$emoji_required" -eq 0 ] || fail "After the colon comes one of the emoji below, then a space."
    ;;
esac
