# Engineering decisions

Why each tool is here, and what was considered instead. Checked on 7 December 2026; versions are pinned in `mise.toml` and `.github/workflows/`.

## Formatting and linting: swift-format

- **Chosen:** Apple's `swift-format`, configured in `.swift-format`. It ships inside Xcode (`xcrun swift-format`), so there is nothing to install and its version follows `.xcode-version`.
- **Considered:** SwiftLint (0.65.1, active). It has many more rules, but it is a second tool with overlapping rules and its own configuration. Not added now; worth revisiting for rules swift-format lacks, such as unused code.
- **Considered:** Periphery for dead code. Its repository was archived in August 2026, so it is not adopted.

## Tool versions: mise

- **Chosen:** `mise` with `mise.toml` and `mise.lock`. One file names the exact version of every command-line tool; the lockfile records download URLs and SHA-256 checksums for macOS arm64 and Linux x64, so a laptop and CI install the same binaries.
- **Considered:** Homebrew (no version pinning), per-tool downloads with checksums in the workflow (worked, but the versions then lived in two places).
- Xcode is not managed by mise. `.xcode-version` records it and CI fails if the runner's Xcode differs.
- After changing a version, refresh the lockfile with `mise lock --platform macos-arm64,linux-x64`. CI installs with `--locked`, so an entry that is missing from the lockfile fails there.
- Betterleaks is installed from mise's registry (the aqua backend), which verifies each download; it was first installed straight from its GitHub releases because the registry did not have it yet.

## Secret scanning: Betterleaks

- **Chosen:** Betterleaks 1.10.1, run on staged changes by the pre-commit hook and on the full history in CI.
- **Considered:** Gitleaks 8.30.1. Its last release was in March 2026 and its authors now develop Betterleaks, which keeps the same commands and configuration.
- **Considered:** GitHub secret scanning with push protection. Better, because it blocks the push on GitHub's side, but not offered on a free private repository. It is switched on by `scripts/github-settings.py` once the repository is public.
- A false positive is silenced with a `.betterleaksignore` entry, reviewed in the pull request like any other change.

## Git hooks: lefthook

- **Chosen:** lefthook 2.3.1, configured in `lefthook.yml`. A single binary, fast, plain YAML.
- **Considered:** prek 0.6.0, a Rust rewrite of pre-commit. Promising but pre-1.0, and its hook ecosystem assumes Python tooling this project does not use.
- Hooks are quick and only look at what is being committed or pushed. CI repeats these checks, so skipping a hook (`LEFTHOOK=0`) cannot land unchecked code.
- The pre-push hook stands in for GitHub's branch rules while those cannot be enforced: no pushes to `main`, no unsigned commits, no private email.

## Task runner: mise tasks

- **Chosen:** the tasks in `mise.toml` (`mise tasks` lists them, `mise run <task>` runs one). mise already installs the tools, so the commands live next to the versions they need and there is one tool and one file.
- **Replaced:** `just` 1.59.0 with a `justfile`, used at first. It worked, but it was a second tool to install for something mise does itself.
- **Considered:** Make. Available everywhere, but its tab rules and implicit behaviour make it a poor command runner.
- CI's Linux job runs the same tasks (`mise run secrets`, `mise run lint:workflows`). The macOS job calls `xcodebuild` directly: it needs nothing mise installs, picks its simulator by identifier and pipes the log through xcbeautify, so going through mise there would add an install step for no gain.

### mise features in use

| Feature | Where | Why |
| --- | --- | --- |
| `depends` | `lint`, `ci` | `lint` runs its four checks in parallel |
| `usage` | `build`, `test` | A typed `--simulator` flag (default "iPhone 18 Pro", or `ARRIVATO_SIMULATOR`) and an optional test to run; `mise run test --help` documents them |
| `confirm` | `settings:apply` | It changes the GitHub repository |
| `timeout` | `test` | A hung simulator does not hang the terminal |
| `[vars]` | all Xcode tasks | Project, scheme and build folder are named once |
| `min_version` | top of the file | An older mise stops with a clear message instead of misreading the file |

### mise features left out on purpose

| Feature | Reason |
| --- | --- |
| `[hooks] postinstall` to install the git hooks | A plain `mise install` should not change `.git/hooks`, and CI runs `mise install` too. `mise run setup` does it when asked |
| mise's generated git hook | lefthook does more: staged-file globs, parallel jobs, the pre-push guard |
| Experimental features (`prepare`, task caching, sandboxing, secrets, monorepo tasks, daemons) | Not stable yet; `experimental` stays off |
| Environment profiles (`MISE_ENV`), shell aliases, tool stubs | Nothing here needs them |
| `sources`, which skips a task whose input files did not change | The checks take under a second, and the skip can be wrong: a dry run marks a task as done, and it ignores whether zizmor ran online |
| `locked = true` in the project settings | It applies to the tools of a contributor's own global mise configuration too, which then stop working inside this folder. CI installs with `--locked` instead |
| Generated task documentation | `mise tasks` is always current; a generated file would need a check to stay in sync |

## Versions, changelog and releases: git-cliff

- **Chosen:** git-cliff 2.14.2. It reads the squashed pull requests on `main`, works out the next version (`--bumped-version`) and writes `CHANGELOG.md`, all from `cliff.toml`. `mise run release` opens a release pull request from the maintainer's machine; merging it makes the "Release" workflow create the tag and the GitHub Release. [releasing.md](releasing.md) describes the flow.
- **Considered:** release-please 17, which opens the release pull request by itself. It does not fit here: Actions may not create pull requests in this repository, a pull request opened with the workflow token waits for a click before its checks run, and its JSON updater cannot read the Xcode project file, which has trailing commas. Making it fit would mean loosening those settings or storing a long-lived token.
- **Considered:** GitHub's generated release notes (`.github/release.yml`, removed). They group by label, which is one more thing to set on every pull request, and they do not produce a changelog file or a version.
- **Titles:** Conventional Commits decides sections and versions, so tools keep working; the gitmoji after the colon is for readers. gitmoji's own convention puts the emoji first, which Conventional Commits tools would not parse. `scripts/check-title.sh` is a few lines of shell instead of commitlint, which would bring Node into a project that has none.
- **The changelog** uses the headings "Breaking", "New", "Fixed", "Faster" and "Reverted" rather than Keep a Changelog's "Added", "Changed", "Fixed": close to it, but not the same list.
- Not tested yet, because no release has been made: the "Release" workflow on GitHub. Its script was run end to end against a throwaway repository.

## Signing and the bundle identifier

- **Bundle identifier:** `io.github.badrelmazaz.arrivato` (tests: `.tests` and `.uitests`). It replaces the placeholder `org.arrivato.Arrivato`, which named a domain the project does not own. `io.github.<account>` is a namespace the owner controls without buying a domain. It cannot be changed once a build has been uploaded to App Store Connect.
- **Signing:** automatic, so Xcode creates and renews certificates and profiles. The only capability is Time Sensitive Notifications (`Arrivato/Arrivato.entitlements`); background location is an Info.plist background mode, not a capability.
- **The team ID is not in the repository.** The project's configurations are based on `Config/Signing.xcconfig`, which includes `Config/Local.xcconfig` if it exists. That file is ignored by git and holds `DEVELOPMENT_TEAM`. A contributor fills in their own; simulator builds and CI sign nothing and need no file. **Considered:** the team in the project file, which is what Xcode writes when a team is picked under Signing & Capabilities. Rejected: every contributor would have to change it and keep the change out of their commits. If Xcode has written `DEVELOPMENT_TEAM` into `project.xcproj`, remove it before committing.
- **Export compliance:** `ITSAppUsesNonExemptEncryption` is `NO` in the Info.plist, so App Store Connect does not ask about encryption for each build. It is true while the app uses no encryption of its own; the only network traffic is MapKit's, which the system encrypts. Adding any cryptography means revisiting this.

## Workflow checks: actionlint and zizmor

- actionlint 1.7.12 catches mistakes in workflow syntax and expressions. zizmor 1.33.1 audits workflows for unsafe patterns (unpinned actions, excessive permissions, script injection).
- Both run in CI when a workflow changes and in `mise run lint`.
- ShellCheck 0.11.0 checks the scripts in `scripts/` (`mise run lint:scripts`) and, through actionlint, the shell inside the workflows. It is pinned like the other tools so a laptop reports what CI reports; before, actionlint only found it on GitHub's runner and a style finding surfaced there first.
- **Considered:** `step-security/harden-runner`. Its free tier covers public repositories only, so it is not used.

## CI design

- GitHub's `xcode-27` runner with Xcode 27.2 selected explicitly.
- A first job sorts the changed files so documentation changes do not start the macOS job. On a private repository macOS minutes count tenfold against 2,000 free minutes a month.
- One "Required checks" job reports the overall result, so a skipped job never leaves a pull request waiting.
- No permissions at workflow level; each job asks for what it needs. Actions are pinned to commit SHAs; Dependabot proposes updates monthly, a week after release.
- Logs are rendered with xcbeautify, which is already on the runner.

### Caching

- **In place:** the mise tool cache, through `jdx/mise-action`.
- **Not adopted:** caching Xcode build output. The whole macOS job takes about 1 min 45 s, of which compiling this small app is a fraction; restoring and saving a cache costs a similar amount, and cached DerivedData on hosted runners is known to be unreliable. Revisit when the job passes five minutes or the first Swift package is added.

## Instructions for coding agents: AGENTS.md only

- **Chosen:** one file, `AGENTS.md`, which is the convention several coding agents share.
- **Replaced:** a `CLAUDE.md` whose only content was `@AGENTS.md`, an import. It was needed while Claude Code read only `CLAUDE.md`. Since version 2.1.277 Claude Code reads `AGENTS.md` itself when the folder and its parents have no `CLAUDE.md`, and its documentation says to remove a `CLAUDE.md` that holds nothing else ([How Claude remembers your project](https://code.claude.com/docs/en/memory)).
- A `CLAUDE.md` of any kind would switch that off: when both exist, Claude Code reads `CLAUDE.md` only, unless the user changes a setting on their own machine.
- No `.agents/` folder: Claude Code does not read one, and nothing here needs it. Skills, if any are added, go in `.claude/skills/`.
- With an older Claude Code the file is not loaded and nothing says so. `/memory` lists the instruction files a session has loaded.

## Not adopted, and why

| Tool | Reason |
| --- | --- |
| SwiftLint | Overlaps with swift-format; revisit for specific rules |
| Periphery | Archived |
| prek | Pre-1.0; no advantage here over lefthook |
| harden-runner | Free only on public repositories |
| DerivedData cache | Job is short; cache is unreliable on hosted runners |
| CodeQL workflow file | CodeQL default setup is switched on by the settings tool instead, once public |
