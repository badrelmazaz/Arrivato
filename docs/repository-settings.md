# Repository settings

What the GitHub repository is meant to look like, what is in place today, and what waits for the repository to be public. Audited on 7 December 2026 by reading each setting through the GitHub API.

`scripts/github-settings.py --check` reports the current state at any time; `--apply` sets what differs (`mise run settings:check`, `mise run settings:apply`).

## Why some things wait

The repository is private on GitHub's free plan. On that plan GitHub refuses rulesets and branch protection ("Upgrade to GitHub Pro or make this repository public"), secret scanning, private vulnerability reporting, code scanning, auto-merge and approval for fork pull requests. All of them are free once the repository is public.

Until then the same rules are kept locally: a pre-push hook refuses pushes to `main`, unsigned commits and commits with a private email, and CI fails a pull request whose commits are not verified.

## Audit

| Practice | State | Status |
| --- | --- | --- |
| **Branches and merging** | | |
| `main` protected: no direct or force pushes, no deletion | Ruleset saved in `.github/rulesets/main.json` | Needs public |
| Changes only through pull requests | Same ruleset; local pre-push hook meanwhile | Needs public |
| Signed commits required | Same ruleset; pre-push hook and CI check meanwhile | Needs public |
| Required status checks ("Required checks", "Pull request title") | Same ruleset | Needs public |
| Branch must be up to date before merging | Not required: with one maintainer and squash merges it only adds re-runs. Revisit when there are regular contributors | Decided against |
| Review conversations resolved before merging | Same ruleset | Needs public |
| Stale approvals dismissed on a new push | Same ruleset (no approvals are required yet) | Needs public |
| Squash is the only merge method, also in the ruleset | Same ruleset; already the only method in the repository settings | Needs public |
| Pull request title follows Conventional Commits | `.github/workflows/pr-title.yml` | Applied |
| Nobody may bypass the rules, the owner included | Same ruleset (no bypass list). The owner can still merge their own pull requests: no approval is required | Needs public |
| Linear history | Same ruleset; squash is the only merge method | Needs public |
| Release tags `v*` cannot be moved or deleted | `.github/rulesets/release-tags.json` | Needs public |
| Squash merge only; the commit takes the pull request's title and lists the squashed commits | On | Applied |
| Branches deleted after merge | On | Applied |
| "Update branch" button on pull requests | On | Applied |
| Auto-merge | Refused on this plan | Needs public |
| **Actions** | | |
| Workflow token read-only by default | On | Applied |
| Actions may not create or approve pull requests | On | Applied |
| Only GitHub's own actions plus a named allowlist | On | Applied |
| Actions must be pinned to a commit | On | Applied |
| Logs and artifacts kept 14 days (was 90) | On | Applied |
| Outside contributors' workflows wait for approval | Refused on a private repository | Needs public |
| No secrets or variables defined | None | Applied |
| No `pull_request_target`, no untrusted text in `run:` | Checked by zizmor in CI | Applied |
| **Security** | | |
| Dependabot alerts | On | Applied |
| Dependabot security updates | On | Applied |
| Dependabot version updates, monthly and grouped | `.github/dependabot.yml` | Applied |
| Secret scanning and push protection | Not offered on this plan | Needs public |
| Secret scan of the full history in CI (Betterleaks) | In `ci.yml` | Applied |
| Private vulnerability reporting | Not offered on a private repository | Needs public |
| Code scanning (CodeQL default setup) | Not offered on this plan | Needs public |
| OpenSSF Scorecard | Workflow present, skipped while private | Needs public |
| **Community files** | | |
| README, LICENSE (MPL-2.0), CONTRIBUTING, SECURITY | Present | Applied |
| Issue forms and pull request template | Present | Applied |
| CODEOWNERS | `* @badrelmazaz` | Applied |
| Code of conduct | None | Skipped: needs a contact address the owner is happy to publish |
| Description and topics | Set | Applied |
| Homepage | None yet | Not applicable until there is a website or App Store page |
| Labels for Dependabot | Created | Applied |
| Immutable releases: the tag and the files of a published release cannot be changed | In the settings tool; run `mise run settings:apply` once this is merged | To apply |
| Wiki, Projects, Discussions | Off | Applied |
| **Access** | | |
| Collaborators | Only the owner | Applied |
| Deploy keys, webhooks | None | Applied |
| Environments | None | Not applicable until there is a release workflow |

## Account settings

These belong to the owner's GitHub account, not to the repository, and no tool can set them:

1. Two-factor authentication or a passkey. <https://github.com/settings/security>
2. "Keep my email addresses private" and "Block command line pushes that expose my email". Without the first, merging a pull request on github.com writes the account's primary email into the commit. <https://github.com/settings/emails>
3. Vigilant mode ("Flag unsigned commits as unverified"), so a commit that claims to be the owner's but is not signed shows as Unverified. <https://github.com/settings/keys>

The repository can only confirm the second from the outside: every commit on `main` carries a no-reply address, which CI checks on each pull request.

## Going public

Decided: the repository goes public once pull requests #1 to #3 are merged and the checks below hold. Do not flip the switch before every line is ticked.

- [ ] Pull requests #1, #2 and #3 are merged into `main`.
- [ ] `mise run secrets` (Betterleaks, full history) reports no leaks, and a second scanner agrees.
- [ ] No private email in any commit on any pushed branch (`git log --all --format='%ae %ce'`), in trailers, or in files.
- [ ] No private data in the tree: local paths, device identifiers, team IDs, screenshots.
- [ ] No private data in the titles, descriptions and comments of pull requests and issues, or in the repository description: they become public too.
- [ ] Every remote branch is either merged or wanted; stale ones deleted.
- [ ] README, LICENSE, SECURITY.md and CONTRIBUTING.md read correctly for an outside reader.
- [ ] The account settings above are in place.
- [ ] No Actions secrets are defined and no workflow uses `pull_request_target`.

Then:

1. `gh repo edit badrelmazaz/Arrivato --visibility public --accept-visibility-change-consequences`
2. `mise run settings:apply`, then `mise run settings:check` until it reports nothing to change.
3. Confirm a direct push to `main` and an unsigned commit are both rejected.
4. Confirm CI passes on the next pull request. The Scorecard workflow runs on the next push to `main` and then weekly.
