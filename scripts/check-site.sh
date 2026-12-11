#!/bin/sh
# Builds the website the strict way and checks what was built:
#
#   - a warning from Hugo stops the build;
#   - every link between the pages, and every "#heading" part of a link,
#     leads somewhere;
#   - the pages hold no script and load nothing from another server, as
#     PRIVACY.md promises.
#
# Usage: scripts/check-site.sh        (also: mise run site:check)
set -eu

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

# Built for the address "/", so that the links can be followed on disk.
# Not --quiet: it would hide the warning that stopped the build.
hugo --source site --destination "$out" --baseURL / --panicOnWarning

lychee --offline --include-fragments --no-progress \
  --index-files index.html --root-dir "$out" "$out"

fail=0

# The site is built without any script. If it ever needs one, this check and
# PRIVACY.md change in the same pull request.
if grep -rIil --include='*.html' '<script' "$out"; then
  echo "error: the pages above contain a <script> element." >&2
  fail=1
fi

# Anything a browser would fetch by itself from another server: a picture, a
# stylesheet, a font, a frame. Ordinary links to other websites are fine.
# "//host/…" counts too: it names another server without the "https:".
outside='(src|srcset|poster|data)="?(https?:)?//|<link[^>]*href="?(https?:)?//|url\(["'"'"']?(https?:)?//|@import'
if grep -rIEn --include='*.html' --include='*.css' "$outside" "$out"; then
  echo "error: the lines above load something from another server." >&2
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  exit 1
fi
echo "The built website is fine: $(find "$out" -name '*.html' | wc -l | tr -d ' ') pages checked."
