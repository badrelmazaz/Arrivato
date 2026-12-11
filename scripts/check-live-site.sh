#!/bin/sh
# Checks the published website after a publication: that the version now
# served is the one just built, and that its main pages answer.
#
# Usage: scripts/check-live-site.sh <address of the site> <commit>
#
# Each page carries the commit it was built from in a "revision" meta tag
# (site/layouts/_partials/head.html). GitHub Pages can take a minute to serve
# a new version, so the first check is tried again every 15 seconds until five
# minutes have passed. No request waits longer than 10 seconds, so the whole
# script ends within about seven minutes, inside the 10 the job is given in
# .github/workflows/site.yml.
set -eu

url=${1:?"usage: check-live-site.sh <address of the site> <commit>"}
revision=${2:?"usage: check-live-site.sh <address of the site> <commit>"}
url=${url%/}/

start=$(date +%s)
while :; do
  page=$(curl --fail --silent --show-error --location --max-time 10 "$url" || true)
  # The quotes are optional: the build removes those it can.
  if printf '%s' "$page" | grep -q "name=\"\{0,1\}revision\"\{0,1\} content=\"\{0,1\}$revision"; then
    break
  fi
  waited=$(($(date +%s) - start))
  if [ "$waited" -ge 300 ]; then
    echo "error: $url does not serve revision $revision after $waited seconds." >&2
    exit 1
  fi
  sleep 15
done
echo "$url serves revision $revision."

fail=0
for path in help/ help/add-a-stop/ privacy/ support/ whats-new/ logo.svg robots.txt sitemap.xml; do
  status=$(curl --silent --output /dev/null --write-out '%{http_code}' --location --max-time 10 "$url$path" || true)
  if [ "$status" = 200 ]; then
    echo "ok     $path"
  else
    echo "error  $path answered $status" >&2
    fail=1
  fi
done

# A page that does not exist must say so, not show the home page.
status=$(curl --silent --output /dev/null --write-out '%{http_code}' --max-time 10 "${url}no-such-page/" || true)
if [ "$status" = 404 ]; then
  echo "ok     a missing page answers 404"
else
  echo "error  a missing page answered $status" >&2
  fail=1
fi

exit "$fail"
