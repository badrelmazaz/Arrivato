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
- **Also on:** GitHub secret scanning with push protection, which blocks a push on GitHub's side. Betterleaks stays because it runs earlier, before a commit exists, and because it scans the whole history in CI.
- A false positive is silenced with a `.betterleaksignore` entry, reviewed in the pull request like any other change.

## Git hooks: lefthook

- **Chosen:** lefthook 2.3.1, configured in `lefthook.yml`. A single binary, fast, plain YAML.
- **Considered:** prek 0.6.0, a Rust rewrite of pre-commit. Promising but pre-1.0, and its strength is the catalogue of hooks written for pre-commit, which nothing here uses.
- Hooks are quick and only look at what is being committed or pushed. CI repeats these checks, so skipping a hook (`LEFTHOOK=0`) cannot land unchecked code.
- The pre-push hook checks what GitHub's rules for `main` would refuse (a push to `main`, an unsigned commit) and one thing they do not check, a private email address, before anything leaves the machine.

## Task runner: mise tasks

- **Chosen:** the tasks in `mise.toml` (`mise tasks` lists them, `mise run <task>` runs one). mise already installs the tools, so the commands live next to the versions they need and there is one tool and one file.
- **Replaced:** `just` 1.59.0 with a `justfile`, used at first. It worked, but it was a second tool to install for something mise does itself.
- **Considered:** Make. Available everywhere, but its tab rules and implicit behaviour make it a poor command runner.
- CI's Linux job runs the same tasks (`mise run secrets`, `mise run lint:scripts`, `mise run lint:python`, `mise run lint:docs`, `mise run lint:workflows`, and for the website `mise run site:build`, `mise run lint:site` and `mise run site:check`). The macOS jobs call `xcodebuild` directly: they pick their simulator by identifier and pipe the log through xcbeautify, which a task made for a laptop does not do. They take one tool from mise, uv, which runs the Python scripts that pick the simulator and summarise the coverage.

### mise features in use

| Feature | Where | Why |
| --- | --- | --- |
| `depends` | `lint`, `ci` | `lint` runs its checks in parallel |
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
- **Considered:** `step-security/harden-runner`, which watches what a job does on the runner. Its free tier covers public repositories, which this now is. Not adopted yet: it is one more third-party action in every job, and the jobs here have a read-only token and no secrets to protect.

## Python scripts: uv, ruff and ty

Three scripts in `scripts/` are Python and use only the standard library: `github-settings.py`, `coverage-summary.py` and `pick-simulator.py`. Checked on 11 December 2026.

- **Chosen:** uv 0.13.13 runs them. Each script starts with `#!/usr/bin/env -S uv run --managed-python --script` and a block of inline metadata ([PEP 723](https://peps.python.org/pep-0723/)) that names its Python, `requires-python = "==3.15.*"`. uv downloads that Python the first time and keeps it in its own folder. Before, the scripts ran on whichever `python3` came first on the `PATH`, which was 3.9 on one Mac and something else on the CI runner, so they had to avoid anything newer.
- `--managed-python` makes uv use the Python it downloads itself and never one that happens to be installed, so a laptop and CI run the same build. Which builds a uv release can download is fixed in that release, so the version in `mise.lock` decides the patch version too.
- The scripts have no dependencies, so there is no lockfile for them. A script that gains one lists it in its header and is locked with `uv lock --script`.
- **Chosen:** ruff 0.17.6 for lint rules and formatting, configured in `ruff.toml`. The rules are ruff's defaults, about 400 since ruff 0.16, plus `ANN`, which asks for type annotations on every function. Lines are up to 120 characters, as the scripts already were.
- `ruff.toml` repeats the Python version (`target-version`). ruff can read it from the script's header, but only in preview mode for now; when that is stable the line can go.
- **Chosen:** ty 1.3.0 for types. Its first stable release, 1.0, came out on 1 December 2026, and Astral recommends it for production from that version on. It reads the Python version from each script's header. Its way of installing a script's dependencies through uv is still in preview and is left off: there are none to install.
- **Considered:** mypy and Pyright. mypy needs a Python environment of its own and Pyright needs Node; ruff, ty and uv are one binary each, pinned in `mise.toml` like the other tools.
- **Considered:** letting mise install Python. The version would then live in `mise.toml`, away from the scripts, and a script run outside mise would fall back to any `python3`. With the header, the script itself says what it needs.
- `mise run lint:python` runs `ruff check`, `ruff format --check` and `ty check`, and then has uv set up the Python each script asks for, so a version that the pinned uv cannot provide fails on any machine and not only where the script is used. CI's Linux job runs it on every pull request, and the pre-commit hook runs ruff and ty on the Python files being committed. `mise run format` formats them.
- To move to a newer Python, change `requires-python` in each script and `target-version` in `ruff.toml`. uv has to be new enough to know that version.

## CI design

- GitHub's `xcode-27` runner with Xcode 27.2 selected explicitly.
- A first job sorts the changed files so documentation changes do not start the macOS job. Minutes are free for a public repository, but the macOS runners it gets are slow: building and testing takes seven to eight minutes there against one and a half on the runners a private repository gets, and a runner is sometimes not available for twenty minutes.
- One "Required checks" job reports the overall result, so a skipped job never leaves a pull request waiting.
- No permissions at workflow level; each job asks for what it needs. Actions are pinned to commit SHAs; Dependabot proposes updates monthly, a week after release.
- Logs are rendered with xcbeautify, which is already on the runner.

### Caching

- **In place:** the mise tool cache, through `jdx/mise-action`.
- **Not adopted yet:** caching Xcode build output. When this was decided the macOS job took under two minutes. On the slower runners of a public repository it takes seven to eight, most of it compiling, so a cache is worth trying now; cached DerivedData on hosted runners has a reputation for being unreliable, which is why it needs a trial and not just a setting.

## Instructions for coding agents: AGENTS.md only

- **Chosen:** one file, `AGENTS.md`, which is the convention several coding agents share.
- **Replaced:** a `CLAUDE.md` whose only content was `@AGENTS.md`, an import. It was needed while Claude Code read only `CLAUDE.md`. Since version 2.1.277 Claude Code reads `AGENTS.md` itself when the folder and its parents have no `CLAUDE.md`, and its documentation says to remove a `CLAUDE.md` that holds nothing else ([How Claude remembers your project](https://code.claude.com/docs/en/memory)).
- A `CLAUDE.md` of any kind would switch that off: when both exist, Claude Code reads `CLAUDE.md` only, unless the user changes a setting on their own machine.
- No `.agents/` folder: Claude Code does not read one, and nothing here needs it. Skills, if any are added, go in `.claude/skills/`.
- With an older Claude Code the file is not loaded and nothing says so. `/memory` lists the instruction files a session has loaded.
## Interface: system components, adaptive layout, Liquid Glass

- **Chosen:** standard SwiftUI components first. Bars, sheets and lists pick up Liquid Glass on iOS 26 and later by themselves. The app adds glass in one place only: the "Choose on the map" button pinned above the keyboard in search (`safeAreaBar` with `.buttonStyle(.glass)`), with `safeAreaInset` on a bar material as the fallback on iOS 17 and 18. Apple asks for glass on the navigation layer, not on content.
- Every screen is checked at the largest accessibility text size. Rows that sit side by side switch to stacked with `dynamicTypeSize.isAccessibilitySize` and `AnyLayout`; sizes that must follow the text use `@ScaledMetric`. Tap areas are at least 44 points.
- **Review aids:** the agent skills that ship with Xcode 27.2 (SwiftUI, Dynamic Type, VoiceOver and contrast; `xcrun agent skills export`) and Paul Hudson's SwiftUI Pro (MIT). They are checklists for reviewing the views. Nothing from them is in the build.
- **Considered:** Axiom, a larger skill collection with the most thorough Human Interface Guidelines reference. Not installed: it is a plugin with session hooks and bundled binaries, more than a checklist needs.

## App icon and colours

- **Chosen:** an Icon Composer document, `Arrivato/AppIcon.icon`, the format Xcode 26 introduced. The mark is a letter A with an amber dot, a stop, for its crossbar: two vector layers on a teal gradient. iOS renders the default, dark, clear and tinted variants from it, and the asset compiler writes flat PNG icons for iOS 17 and 18. Preview a variant with `ictool`, which is inside Icon Composer in Xcode.
- The same shapes, flattened, are `assets/logo.svg`, the logo in the README, and `assets/social-preview.svg`. They are separate files because GitHub cannot draw an `.icon` document. `assets/README.md` lists what each file is for and what to change together.
- **Chosen:** one top-level `assets/` folder for the mark and the pictures of the app, so they are not mixed into the documentation or the app's sources. The app's icon itself has to stay in `Arrivato/`, where Xcode builds it.
- **Considered:** an `AppIcon` image set in the asset catalog. It needs one bitmap per variant and gets no Liquid Glass treatment.
- Colours are colour sets in `Arrivato/Assets.xcassets`, each with a light and a dark value, used through the generated symbols (`Color(.kindTram)`). Every value has at least 4.5:1 contrast on the list backgrounds, computed with the WCAG 2.1 formula. The system green and orange are about 2.2:1 on white, so the status icons use darker values in light mode.
- The accent colour and the icon are set by two build settings on the app target, written with `xcrun xcodeproj setting set`.

## Documentation: Markdown in the repository, a website for users

- **Chosen:** every page is a Markdown file in this repository, read on GitHub. [README.md](README.md) in this folder lists them. Decisions about the app are one file each in [decisions/](decisions/README.md), after the MADR 4.0 template; choices of development tools stay on this page.
- **Chosen:** lychee 0.24.2 for the links (`lychee.toml`), checked on 9 December 2026. `mise run lint:docs` checks the links between the files and to their headings without the network, locally and in CI. `mise run lint:docs:web` also follows links to other websites; it is run by hand, because a website that is down or limits requests would fail a pull request that did nothing wrong.
- **Chosen for people who use the app:** a small website in `site/`, built by Hugo 0.171.2 and published to GitHub Pages by `.github/workflows/site.yml`. It holds the help pages, the privacy policy and the support page; App Store Connect requires a privacy policy URL and a support URL. Hugo is one pinned binary, like the other tools here. It is the standard build: the site has no Sass files, which is what the extended build is for, and Hugo's recent releases have no extended build for macOS.
- **Chosen:** the site's own layouts and one stylesheet, with no theme and no script (`site/layouts/`, `site/assets/css/site.css`). The site first used the Hextra 0.13.0 documentation theme. It worked, but it looked like every other documentation site, and it brought Go to fetch the theme, a search script of 46 kB for nine pages, and a stored light or dark choice. A dozen short templates replaced it on 11 December 2026. Light and dark follow the device.
- The site loads nothing from other servers. Its typeface, Jost (SIL Open Font License), is kept in `site/assets/fonts/` with its source and checksums; the files come from version 5.3.1 of the `@fontsource-variable/jost` package. The site's icon, the card shown when a link is shared and the pictures of the app are the files in `assets/`, mounted into the site, so there is one copy of each. One exception: on the teal of the home page the mark is drawn without its square, so `site/layouts/_partials/header.html` repeats its two shapes.
- The privacy policy and the changelog have one source each, `PRIVACY.md` and `CHANGELOG.md`; the site's pages show those files through a small shortcode.
- **Chosen for the stylesheet:** Biome 2.6.10 (`biome.json`), checked on 11 December 2026. One pinned binary lints and formats `site/assets/css/site.css`: `mise run lint:site` in CI and in the commit hook, `mise run format:site` to fix. It finds what a browser silently ignores, such as a misspelt property or one written twice. Besides its own `biome.json` it is limited to the stylesheet, on purpose: its Markdown formatter puts a blank line inside the front matter of the pages, and it does not format YAML. One rule is off, `noDescendingSpecificity`, because the stylesheet is ordered by part of the page and not by selector weight.
- **Chosen for the built pages:** `mise run site:check` (`scripts/check-site.sh`). It builds the site with `--panicOnWarning`, has lychee follow every link between the built pages and every `#heading` part, and fails if a page holds a script (a `<script>` element, an event attribute such as `onclick`, a `javascript:` address) or loads anything from another server. [PRIVACY.md](../PRIVACY.md) says the website has no analytics, stores nothing in the browser and loads nothing from other servers. Pages without a script can do neither of the first two, so the promise is tested and not only written.
- **Chosen after a publication:** the last job of `.github/workflows/site.yml` runs `scripts/check-live-site.sh`. Each page carries the commit it was built from in a `revision` meta tag; the job waits until the public address serves that commit, then asks for the main pages and for one that does not exist. A publication GitHub accepted but that serves the old pages, or none, turns the run red.
- **Considered:** the Oxc tools. oxlint 1.97 checks JavaScript and TypeScript only, and the site has neither. oxfmt 0.82 formats CSS, Markdown, YAML and TOML in one binary, which is more than Biome covers, but it is in beta before 1.0, and its binary without Node is published only on GitHub Releases. Worth another look at 1.0.
- **Considered:** Stylelint, and an accessibility audit of the built pages with axe, pa11y or Lighthouse. All need Node, and the audits a browser as well, which the repository has kept out so far. An audit job is the first thing to add if the site grows.
- **Considered:** a formatter for the templates. Hugo's own, gotmplfmt, is not finished; Prettier's plugin for Go templates needs Node.
- **Considered:** Astro Starlight 0.43. The strongest documentation framework at the time, with better handling of missing translations, but it brings Node and a lockfile of about 380 npm packages for a handful of pages.
- **Considered:** Material for MkDocs (feature work has ended), Zensical (0.1, in beta, no translations yet), VitePress (2.0 still alpha), Docusaurus (more than a few pages need), and hand-written HTML without a generator (every page would repeat the header and the foot).
- The few words in the layouts ("Next", "Edit this page on GitHub", the line at the foot) are written in English there. A translated site moves them into `site/i18n/` files besides translating the pages.
- **Considered:** a tool for the decision records (adr-tools, Log4brains). The records are a template and a folder; a generator for a handful of files is not needed.
- **Considered:** a Markdown style checker. rumdl 0.4.1 is a single binary that would fit here, but it is pre-1.0; markdownlint-cli2 needs Node. Neither is added: no problem in these files has yet come from style.
- **Considered:** a DocC website for the code. DocC documents a library's interface, and the app has none that anyone imports; building it needs a macOS runner. The `///` comments use DocC syntax, so Xcode shows them in Quick Help and a site can be built from them once shared code moves into a Swift package.

## Not adopted, and why

| Tool | Reason |
| --- | --- |
| SwiftLint | Overlaps with swift-format; revisit for specific rules |
| Periphery | Archived |
| prek | Pre-1.0; no advantage here over lefthook |
| rumdl, markdownlint-cli2 | Markdown style has not been a problem; rumdl is pre-1.0 and markdownlint-cli2 needs Node |
| oxlint, oxfmt | oxlint is for JavaScript, which the website does not have; oxfmt is pre-1.0. Biome checks the stylesheet |
| Stylelint, axe, pa11y, Lighthouse | Need Node, and the audits a browser too; revisit if the website grows |
| DocC website | Nothing imports the app's code yet; revisit when there is a Swift package |
| harden-runner | Possible now; little to protect in jobs with a read-only token and no secrets |
| DerivedData cache | Worth a trial now that the job takes seven to eight minutes |
| CodeQL for Swift | Default setup covers the workflows and scripts; its automatic build fails on this Xcode project format ("no Swift target"), so Swift needs a hand-written workflow with its own build step |
