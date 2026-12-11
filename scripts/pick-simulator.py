#!/usr/bin/env -S uv run --managed-python --script
# uv runs this file with the Python version named below, which it downloads
# when it is missing. See "Python scripts" in docs/engineering.md.
# /// script
# requires-python = "==3.15.*"
# dependencies = []
# ///
"""Print the identifier of an iPhone simulator to test on.

    scripts/pick-simulator.py

The first iPhone of the newest general iOS runtime. Runtimes made for a single
device model are skipped. Used by CI, where the installed simulators change
with the runner image. The identifier goes to standard output and the name of
the simulator to standard error, so it shows in the log.
"""

import json
import re
import subprocess
import sys
from typing import Any

LIST_DEVICES = ["xcrun", "simctl", "list", "devices", "available"]


def version(runtime: str) -> list[int]:
    """The numbers in a runtime's identifier: 27 and 2 for "...SimRuntime.iOS-27-2"."""
    return [int(number) for number in re.findall(r"\d+", runtime.split("SimRuntime.")[-1])]


def pick(devices: dict[str, list[dict[str, Any]]]) -> tuple[str, dict[str, Any]] | None:
    """The newest general iOS runtime that has an iPhone, and its first iPhone."""
    general = (runtime for runtime in devices if re.search(r"SimRuntime\.iOS(-\d+)+$", runtime))
    for runtime in sorted(general, key=version, reverse=True):
        phones = [device for device in devices[runtime] if device["name"].startswith("iPhone")]
        if phones:
            return runtime, phones[0]
    return None


def main() -> None:
    listing = subprocess.run([*LIST_DEVICES, "--json"], check=True, stdout=subprocess.PIPE, text=True).stdout
    picked = pick(json.loads(listing)["devices"])
    if picked is None:
        print("No iPhone simulator found.", file=sys.stderr)
        subprocess.run(LIST_DEVICES, check=False, stdout=sys.stderr)
        sys.exit(1)
    runtime, phone = picked
    print(f"{phone['name']} ({phone['udid']}), {runtime.split('SimRuntime.')[-1]}", file=sys.stderr)
    print(phone["udid"])


if __name__ == "__main__":
    main()
