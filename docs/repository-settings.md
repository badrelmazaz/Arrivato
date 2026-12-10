# Repository settings

What the GitHub repository is meant to look like and what is in place. Last audited on 8 December 2026 by reading each setting back through the GitHub API.

`scripts/github-settings.py --check` reports the current state at any time; `--apply` sets what differs (`mise run settings:check`, `mise run settings:apply`).

The repository has been public since 7 December 2026. Until then GitHub's free plan refused rulesets, secret scanning, private vulnerability reporting, code scanning, auto-merge and approval for outside contributors' workflows; all of them were switched on the same day.

A pre-push git hook still refuses pushes to `main`, unsigned commits and commits with a private email. GitHub would refuse them too; the hook says so before anything leaves the machine.

## Audit

| Practice | State | Status |
| --- | --- | --- |
| **Branches and merging** | | |
| `main` protected: no direct or force pushes, no deletion | Ruleset "Protect main", from `.github/rulesets/main.json` | Applied |
| Changes only through pull requests | Same ruleset | Applied |
| Signed commits required | Same ruleset; CI also checks the commits of a pull request | Applied |
| Required status checks ("Required checks", "Pull request title") | Same ruleset | Applied |
| Branch must be up to date before merging | Not required: with one maintainer and squash merges it only adds re-runs. Revisit when there are regular contributors | Decided against |
| Review conversations resolved before merging | Same ruleset | Applied |
| Stale approvals dismissed on a new push | Same ruleset (no approvals are required yet) | Applied |
| Squash is the only merge method, also in the ruleset | Same ruleset; already the only method in the repository settings | Applied |
| Pull request title follows Conventional Commits | `.github/workflows/pr-title.yml` | Applied |
| Nobody may bypass the rules, the owner included | Same ruleset (no bypass list). The owner can still merge their own pull requests: no approval is required | Applied |
| Linear history | Same ruleset; squash is the only merge method | Applied |
| Release tags `v*` cannot be moved or deleted | `.github/rulesets/release-tags.json` | Applied |
| Squash merge only; the commit takes the pull request's title and lists the squashed commits | On | Applied |
| Branches deleted after merge | On | Applied |
| "Update branch" button on pull requests | On | Applied |
| Auto-merge | Allowed | Applied |
| **Actions** | | |
| Workflow token read-only by default | On | Applied |
| Actions may not create or approve pull requests | On | Applied |
| Only GitHub's own actions plus a named allowlist | On | Applied |
| Actions must be pinned to a commit | On | Applied |
| Logs and artifacts kept 14 days (was 90) | On | Applied |
| Outside contributors' workflows wait for approval | On, for every outside contributor | Applied |
| No secrets or variables defined | None | Applied |
| GitHub Pages publishes what the "Website" workflow builds, not a branch | `scripts/github-settings.py` (source: GitHub Actions) | To apply once, before the website is merged. Merged first, the workflow's first run fails; start it again by hand after applying |
| The repository's website field points at the site | `scripts/github-settings.py` | To apply once, with the setting above |
| No `pull_request_target`, no untrusted text in `run:` | Checked by zizmor in CI | Applied |
| **Security** | | |
| Dependabot alerts | On | Applied |
| Dependabot security updates | On | Applied |
| Dependabot version updates, monthly and grouped | `.github/dependabot.yml` | Applied |
| Secret scanning and push protection | On | Applied |
| Secret scan of the full history in CI (Betterleaks) | In `ci.yml` | Applied |
| Private vulnerability reporting | On | Applied |
| Code scanning (CodeQL default setup) | On for the workflows and the scripts. Not for Swift: CodeQL's automatic build does not understand this Xcode project format yet | Applied in part |
| OpenSSF Scorecard | Runs on every push to `main` and weekly. First score: 6.5 of 10; see below | Applied |
| **Community files** | | |
| README, LICENSE (MPL-2.0), CONTRIBUTING, SECURITY | Present | Applied |
| Issue forms and pull request template | Present | Applied |
| CODEOWNERS | `* @badrelmazaz` | Applied |
| Code of conduct, support notes | From the owner's account-wide defaults in `badrelmazaz/.github` | Applied |
| Description and topics | Set | Applied |
| Homepage | None yet | Not applicable until there is a website or App Store page |
| Labels for Dependabot | Created | Applied |
| Immutable releases: the tag and the files of a published release cannot be changed | On | Applied |
| Wiki, Projects, Discussions | Off | Applied |
| **Access** | | |
| Collaborators | Only the owner | Applied |
| Deploy keys, webhooks | None | Applied |
| Environments | None yet. The "Website" workflow publishes to `github-pages`, which appears with the first publication | To check once the website is published |

## Account settings

These belong to the owner's GitHub account, not to the repository, and no tool can set them:

1. Two-factor authentication or a passkey. <https://github.com/settings/security>
2. "Keep my email addresses private" and "Block command line pushes that expose my email". Without the first, merging a pull request on github.com writes the account's primary email into the commit. <https://github.com/settings/emails>
3. Vigilant mode ("Flag unsigned commits as unverified"), so a commit that claims to be the owner's but is not signed shows as Unverified. <https://github.com/settings/keys>

The repository can only confirm the second from the outside: every commit on `main` carries a no-reply address, which CI checks on each pull request.

## The Scorecard result

OpenSSF Scorecard gave 6.5 of 10 on its first run. Ten of its checks score 10 (pinned dependencies, token permissions, no dangerous workflows, no binaries, a security policy, a licence, a dependency update tool, CI tests, no known vulnerabilities). The low ones describe a young project with one maintainer rather than something to repair:

| Check | Score | Why | What would raise it |
| --- | --- | --- | --- |
| Code-Review | 0 | No change was approved by a second person | A second maintainer |
| Maintained | 0 | The repository is younger than 90 days | Time |
| Branch-Protection | 3 | No approving review is required, because there is nobody to give one | A second maintainer |
| Contributors | 3 | One contributor | Contributors |
| SAST | 5 | Code scanning does not cover every commit, and not Swift | CodeQL for Swift, once it can build the project |
| Fuzzing | 0 | No fuzzing | Not planned for an app with no parser or network protocol of its own |
| CII-Best-Practices | 0 | No OpenSSF Best Practices badge | The owner filling in the self-assessment at <https://www.bestpractices.dev> |

## How the repository went public

Kept as a record of what was checked on 7 December 2026, before the visibility was changed:

- The full history of every branch and of every pull request was scanned for secrets (Betterleaks and a pattern search): nothing.
- Every author and committer address in every commit was a GitHub no-reply address.
- No local paths, device identifiers, team identifiers or screenshots in the tree; no private data in pull request titles, descriptions or comments.
- No Actions secrets or variables were defined, and no workflow used `pull_request_target`.

Afterwards the settings tool applied everything in the table above and read it back, and `mise run settings:check` reported nothing left to change.
