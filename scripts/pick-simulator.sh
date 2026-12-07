#!/bin/sh
# Prints the identifier of an iPhone simulator to test on: the first iPhone
# of the newest general iOS runtime. Runtimes made for a single device model
# are skipped. Used by CI, where the installed simulators change with the
# runner image.
set -eu

udid=$(xcrun simctl list devices available --json | python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
def version(runtime):
    return [int(n) for n in re.findall(r"\d+", runtime.split("SimRuntime.")[-1])]
general = (r for r in devices if re.search(r"SimRuntime\.iOS(-\d+)+$", r))
for runtime in sorted(general, key=version, reverse=True):
    phones = [d for d in devices[runtime] if d["name"].startswith("iPhone")]
    if phones:
        print(phones[0]["udid"])
        break
')
if [ -z "$udid" ]; then
  echo "No iPhone simulator found." >&2
  xcrun simctl list devices available >&2
  exit 1
fi
xcrun simctl list devices available | grep "$udid" >&2
echo "$udid"
