#!/bin/sh
# Builds the website the strict way and checks what was built:
#
#   - a warning from Hugo stops the build;
#   - every link between the pages, and every "#heading" part of a link,
#     leads somewhere;
#   - the pages hold no script and load nothing from another server. That
#     is how the site keeps what PRIVACY.md says about it: no analytics,
#     nothing stored in the browser, nothing from other servers.
#
# Usage: scripts/check-site.sh        (also: mise run site:check)
set -eu

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

# Built for the address "/", so that the links can be followed on disk, and
# minified as the published site is, so that each tag is on one line for the
# searches below. Not --quiet: it would hide the warning that stopped the
# build.
hugo --source site --destination "$out" --baseURL / --minify --panicOnWarning

lychee --offline --include-fragments --no-progress \
  --index-files index.html --root-dir "$out" "$out"

fail=0

# The site is built without any script: no <script> element, no "onclick" or
# other event attribute, no "javascript:" address. If it ever needs one, this
# check changes in the same pull request, and what PRIVACY.md says about the
# website is checked against what the script does.
script="<script|<[^>]*[[:space:]]on[a-z]+=|(href|src|action)=[\"']?javascript:"
if grep -rIEio --include='*.html' "$script" "$out"; then
  echo "error: the pages above contain a script." >&2
  fail=1
fi

# Anything a browser would fetch by itself from another server: a picture, a
# stylesheet, a font, a frame. Ordinary links to other websites are fine.
# "//host/…" counts too: it names another server without the "https:".
address="(https?:)?//[^\"' >)]*"
pages="(src|srcset|poster|data)=[\"']?$address|srcset=[^>]*[ ,]$address|<link[^>]*href=[\"']?$address|url\\([\"']?$address|<style[^>]*>[^<]*@import"
sheets="url\\([\"']?$address|@import[^;]*$address"
if grep -rIEio --include='*.html' "$pages" "$out"; then
  outside=1
fi
if grep -rIEio --include='*.css' "$sheets" "$out"; then
  outside=1
fi
if [ "${outside:-0}" -ne 0 ]; then
  echo "error: the lines above load something from another server." >&2
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  exit 1
fi
echo "The built website is fine: $(find "$out" -name '*.html' | wc -l | tr -d ' ') pages checked."
