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
- The lockfile was written with mise 2026.1.6, where `mise lock` is still experimental. Regenerate it with `MISE_EXPERIMENTAL=1 mise lock --platform linux-x64,macos-arm64` after changing a version.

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

## Task runner: just

- **Chosen:** `just` 1.59.0 with a `justfile`. `just` lists the tasks; each task is the same command CI runs.
- **Considered:** Make. Available everywhere, but its tab rules and implicit behaviour make it a poor command runner.

## Workflow checks: actionlint and zizmor

- actionlint 1.7.12 catches mistakes in workflow syntax and expressions. zizmor 1.33.1 audits workflows for unsafe patterns (unpinned actions, excessive permissions, script injection).
- Both run in CI when a workflow changes and in `just lint`.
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
