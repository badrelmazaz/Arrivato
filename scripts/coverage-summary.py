#!/usr/bin/env -S uv run --managed-python --script
# uv runs this file with the Python version named below, which it downloads
# when it is missing. See "Python scripts" in docs/engineering.md.
# /// script
# requires-python = "==3.15.*"
# dependencies = []
# ///
"""Print the line coverage of the app from an Xcode result bundle, as Markdown.

    scripts/coverage-summary.py TestResults.xcresult

The total, then one row per source file, least covered first. Used by CI for
the job summary and by `mise run coverage`.
"""

import json
import subprocess
import sys
from typing import Any


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    report = json.loads(
        subprocess.run(
            ["xcrun", "xccov", "view", "--report", "--json", sys.argv[1]], check=True, stdout=subprocess.PIPE, text=True
        ).stdout
    )
    app = next((t for t in report["targets"] if t["name"].endswith(".app")), None)
    if app is None:
        sys.exit("No app target in the coverage report. Was coverage switched on?")

    def row(name: str, item: dict[str, Any]) -> str:
        return f"| {name} | {item['lineCoverage'] * 100:.1f} % | {item['coveredLines']} / {item['executableLines']} |"

    print(f"### Line coverage of {app['name']}: {app['lineCoverage'] * 100:.1f} %\n")
    print("| File | Covered | Lines |")
    print("| --- | ---: | ---: |")
    for item in sorted(app["files"], key=lambda f: (f["lineCoverage"], f["name"])):
        print(row(item["name"], item))
    print(row("**All files**", app))


if __name__ == "__main__":
    main()
