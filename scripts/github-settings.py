#!/usr/bin/env -S uv run --managed-python --script
# uv runs this file with the Python version named below, which it downloads
# when it is missing. See "Python scripts" in docs/engineering.md.
# /// script
# requires-python = "==3.15.*"
# dependencies = []
# ///
"""Check or apply the GitHub settings this repository is meant to have.

    scripts/github-settings.py --check [owner/repo]   # report only
    scripts/github-settings.py --apply [owner/repo]   # change what differs

Safe to run again: a setting already in place is left alone. Some settings are
only offered on public repositories (or a paid plan); those are reported as
"not available" with GitHub's own message and do not stop the run. A call that
fails for another reason is reported as "failed" and the run exits with 1, as
does --check when something differs.

Needs the GitHub CLI (`gh`), signed in as the repository owner.
The rulesets come from .github/rulesets/*.json.
"""

import glob
import json
import os
import subprocess
import sys
from collections.abc import Callable
from typing import Any

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Third-party actions the workflows may use, besides GitHub's own.
ALLOWED_ACTIONS = ["jdx/mise-action@*", "ossf/scorecard-action@*"]

REPOSITORY = {
    "allow_squash_merge": True,
    "allow_merge_commit": False,
    "allow_rebase_merge": False,
    "squash_merge_commit_title": "PR_TITLE",
    # The commit on main lists the squashed commits. Not the pull request's
    # description: that is written for the review, with headings and links.
    "squash_merge_commit_message": "COMMIT_MESSAGES",
    "delete_branch_on_merge": True,
    "allow_update_branch": True,
    "allow_auto_merge": True,
    "has_wiki": False,
    "has_projects": False,
    "has_discussions": False,
    # The website, published by .github/workflows/site.yml.
    "homepage": "https://badrelmazaz.github.io/Arrivato/",
}

SECURITY = {
    "secret_scanning": "enabled",
    "secret_scanning_push_protection": "enabled",
}


class Unavailable(Exception):
    """GitHub does not offer this here, because of the plan or the visibility."""


class Failed(Exception):
    """The call itself went wrong: a rejected value, no network, no login."""


def api(method: str, path: str, body: object = None) -> Any:  # noqa: ANN401, the answers have no single shape
    command = ["gh", "api", "-X", method, path]
    if body is not None:
        command += ["--input", "-"]
    # The exit status is looked at below, to tell "not available" from "failed".
    result = subprocess.run(
        command, input=json.dumps(body) if body is not None else None, capture_output=True, text=True, check=False
    )
    if result.returncode != 0:
        try:
            answer = json.loads(result.stdout)
        except ValueError:
            answer = {}
        message = answer.get("message") or result.stderr.strip() or "request failed"
        if answer.get("errors"):
            message += " " + json.dumps(answer["errors"])
        # 403 and 404 are how GitHub says "not on this plan" or "not for a
        # private repository". Anything else is a real failure.
        if str(answer.get("status")) in ("403", "404") or "private repositories" in message:
            raise Unavailable(message)
        raise Failed(message)
    return json.loads(result.stdout) if result.stdout.strip() else {}


def covers(current: object, wanted: object) -> bool:
    """True when `current` has everything in `wanted`.

    GitHub answers with more than was sent (defaults, ids, fields added
    later), so an exact comparison would report a difference forever.
    Lists of rules and of status checks are matched by their key, in any
    order; other lists must be equal.
    """
    if isinstance(wanted, dict):
        return isinstance(current, dict) and all(covers(current.get(key), value) for key, value in wanted.items())
    if isinstance(wanted, list):
        if not isinstance(current, list):
            return False
        for key in ("type", "context"):
            if wanted and all(isinstance(item, dict) and key in item for item in wanted):
                by_key = {item.get(key): item for item in current if isinstance(item, dict)}
                return len(current) == len(wanted) and all(covers(by_key.get(item[key]), item) for item in wanted)
        return current == wanted
    return current == wanted


def wanted_rulesets() -> list[dict[str, Any]]:
    """The rulesets in .github/rulesets, in the order of their file names."""
    rulesets = []
    for path in sorted(glob.glob(os.path.join(ROOT, ".github", "rulesets", "*.json"))):
        with open(path, encoding="utf-8") as file:
            rulesets.append(json.load(file))
    return rulesets


class Run:
    def __init__(self, repo: str, apply: bool) -> None:
        self.repo = repo
        self.apply = apply
        self.counts = {"ok": 0, "changed": 0, "would change": 0, "not available": 0, "failed": 0}

    def report(self, state: str, name: str, detail: str = "") -> None:
        self.counts[state] += 1
        print(f"{state:>13}  {name}" + (f": {detail}" if detail else ""))

    def setting(self, name: str, read: Callable[[], object], wanted: object, write: Callable[[], object]) -> None:
        """Compares one setting and, when applying, writes it if it differs."""
        try:
            current = read()
        except Unavailable as error:
            current, problem = None, str(error)
        except Failed as error:
            self.report("failed", name, str(error))
            return
        else:
            problem = None
        if problem is None and covers(current, wanted):
            self.report("ok", name)
            return
        if not self.apply:
            if problem:
                self.report("not available", name, problem)
            else:
                self.report("would change", name, f"{json.dumps(current)} -> {json.dumps(wanted)}")
            return
        try:
            write()
            self.report("changed", name)
        except Unavailable as error:
            self.report("not available", name, str(error))
        except Failed as error:
            self.report("failed", name, str(error))

    # Each group below is one area of the repository settings.

    def repository(self) -> None:
        try:
            repo = api("GET", f"repos/{self.repo}")
        except (Unavailable, Failed) as error:
            sys.exit(f"Cannot read {self.repo}: {error}")
        print(f"{self.repo} is {repo['visibility']}.\n")
        for key, wanted in REPOSITORY.items():
            self.setting(
                key,
                lambda key=key: repo.get(key),
                wanted,
                lambda key=key, wanted=wanted: api("PATCH", f"repos/{self.repo}", {key: wanted}),
            )
        analysis = repo.get("security_and_analysis") or {}
        for key, wanted in SECURITY.items():

            def read(key: str = key) -> str:
                if key not in analysis:
                    raise Unavailable("not offered for this repository")
                return analysis[key]["status"]

            self.setting(
                key,
                read,
                wanted,
                lambda key=key, wanted=wanted: api(
                    "PATCH", f"repos/{self.repo}", {"security_and_analysis": {key: {"status": wanted}}}
                ),
            )

    def actions(self) -> None:
        base = f"repos/{self.repo}/actions/permissions"
        self.setting(
            "actions: only selected actions, pinned to a commit",
            lambda: {k: api("GET", base).get(k) for k in ("allowed_actions", "sha_pinning_required")},
            {"allowed_actions": "selected", "sha_pinning_required": True},
            lambda: api("PUT", base, {"enabled": True, "allowed_actions": "selected", "sha_pinning_required": True}),
        )
        wanted = {"github_owned_allowed": True, "verified_allowed": False, "patterns_allowed": sorted(ALLOWED_ACTIONS)}

        def read_selected() -> dict[str, Any]:
            current = api("GET", f"{base}/selected-actions")
            current["patterns_allowed"] = sorted(current.get("patterns_allowed", []))
            return current

        self.setting(
            "actions: allowed third-party actions",
            read_selected,
            wanted,
            lambda: api("PUT", f"{base}/selected-actions", wanted),
        )
        wanted_token = {"default_workflow_permissions": "read", "can_approve_pull_request_reviews": False}
        self.setting(
            "actions: read-only token, may not approve pull requests",
            lambda: api("GET", f"{base}/workflow"),
            wanted_token,
            lambda: api("PUT", f"{base}/workflow", wanted_token),
        )
        self.setting(
            "actions: logs and artifacts kept for 14 days",
            lambda: api("GET", f"{base}/artifact-and-log-retention").get("days"),
            14,
            lambda: api("PUT", f"{base}/artifact-and-log-retention", {"days": 14}),
        )
        self.setting(
            "actions: outside contributors' workflows wait for approval",
            lambda: api("GET", f"{base}/fork-pr-contributor-approval").get("approval_policy"),
            "all_external_contributors",
            lambda: api(
                "PUT", f"{base}/fork-pr-contributor-approval", {"approval_policy": "all_external_contributors"}
            ),
        )

    def security(self) -> None:
        def alerts() -> bool:
            try:
                api("GET", f"repos/{self.repo}/vulnerability-alerts")
                return True
            except Unavailable:
                return False

        self.setting("dependabot alerts", alerts, True, lambda: api("PUT", f"repos/{self.repo}/vulnerability-alerts"))
        self.setting(
            "dependabot security updates",
            lambda: api("GET", f"repos/{self.repo}/automated-security-fixes").get("enabled"),
            True,
            lambda: api("PUT", f"repos/{self.repo}/automated-security-fixes"),
        )
        self.setting(
            "private vulnerability reporting",
            lambda: api("GET", f"repos/{self.repo}/private-vulnerability-reporting").get("enabled"),
            True,
            lambda: api("PUT", f"repos/{self.repo}/private-vulnerability-reporting"),
        )
        # A published release, its tag and its files can then no longer be changed.
        self.setting(
            "immutable releases",
            lambda: api("GET", f"repos/{self.repo}/immutable-releases").get("enabled"),
            True,
            lambda: api("PUT", f"repos/{self.repo}/immutable-releases"),
        )
        self.setting(
            "code scanning (CodeQL default setup)",
            lambda: api("GET", f"repos/{self.repo}/code-scanning/default-setup").get("state"),
            "configured",
            lambda: api("PATCH", f"repos/{self.repo}/code-scanning/default-setup", {"state": "configured"}),
        )

    def pages(self) -> None:
        def read() -> str | None:
            try:
                return api("GET", f"repos/{self.repo}/pages").get("build_type")
            except Unavailable:
                # "Not found" is also the answer while Pages is switched off.
                return None

        def write() -> None:
            method = "POST" if read() is None else "PUT"
            api(method, f"repos/{self.repo}/pages", {"build_type": "workflow"})

        # "workflow": the site is whatever the "Website" workflow publishes,
        # not a branch or a folder.
        self.setting("pages: published by the Website workflow", read, "workflow", write)

    def rulesets(self) -> None:
        try:
            existing = {r["name"]: r["id"] for r in api("GET", f"repos/{self.repo}/rulesets")}
        except Unavailable as error:
            for wanted in wanted_rulesets():
                self.report("not available", f"ruleset: {wanted['name']}", str(error))
            return
        except Failed as error:
            self.report("failed", "rulesets", str(error))
            return
        for wanted in wanted_rulesets():
            name = wanted["name"]
            identifier = existing.get(name)

            def read(identifier: int | None = identifier, wanted: dict[str, Any] = wanted) -> dict[str, Any] | None:
                if identifier is None:
                    return None
                current = api("GET", f"repos/{self.repo}/rulesets/{identifier}")
                # An empty list of who may bypass is left out of the answer.
                current.setdefault("bypass_actors", [])
                return {key: current.get(key) for key in wanted}

            def write(identifier: int | None = identifier, wanted: dict[str, Any] = wanted) -> None:
                if identifier is None:
                    api("POST", f"repos/{self.repo}/rulesets", wanted)
                else:
                    api("PUT", f"repos/{self.repo}/rulesets/{identifier}", wanted)

            self.setting(f"ruleset: {name}", read, wanted, write)


def main() -> None:
    arguments = sys.argv[1:]
    if not arguments or arguments[0] not in ("--check", "--apply"):
        sys.exit(__doc__)
    run = Run(arguments[1] if len(arguments) > 1 else "badrelmazaz/Arrivato", arguments[0] == "--apply")
    run.repository()
    run.actions()
    run.security()
    run.pages()
    run.rulesets()
    print("\n" + ", ".join(f"{count} {state}" for state, count in run.counts.items() if count))
    if run.counts["failed"] or (not run.apply and run.counts["would change"]):
        sys.exit(1)


if __name__ == "__main__":
    main()
