# Contributing to Arrivato

Thank you for your interest. Arrivato is a small, privacy-first app: no account, no server, no tracking. Changes that keep it that way are welcome.

## Licence

Arrivato is under the [Mozilla Public License 2.0](LICENSE). By contributing you agree that your contribution is under the same licence. New Swift files start with the MPL header found at the top of the existing ones.

## Build and test

You need a Mac with Xcode 27.2 and [mise](https://mise.jdx.dev), which installs the other tools at the versions in `mise.toml`.

    mise run setup              # installs the pinned tools and the git hooks
    open Arrivato.xcodeproj

`mise tasks` lists the common tasks: `build`, `test`, `coverage`, `test:ui`, `lint`, `lint:docs`, `format`, `secrets` and `ci`. Run one with `mise run <task>`; `mise run test --help` shows its options, such as running a single test class or choosing the simulator. What the tests cover, and what they cannot, is in [docs/testing.md](docs/testing.md).

The git hooks check what you commit and push: no secrets, formatted Swift, Python scripts that pass ruff and ty, valid workflows, a website stylesheet without mistakes, no accidental copies such as `file 2.swift`, no pushes to `main`, signed commits with a GitHub no-reply email. CI repeats these checks, so a skipped hook cannot land unchecked code. To skip the hooks once, use `LEFTHOOK=0 git commit ...`; to skip only the push rules in an emergency, `ARRIVATO_SKIP_PUSH_CHECKS=1 git push ...`.

Run the unit tests in Xcode with Product > Test, or from Terminal:

    xcodebuild test -project Arrivato.xcodeproj -scheme Arrivato \
      -destination 'platform=iOS Simulator,name=iPhone 18 Pro'

The project uses synchronized folders: a file added under `Arrivato/` or `ArrivatoTests/` joins its target automatically, so pull requests rarely need to touch the project file. If you do change it, run `xcrun xcprojformatter --update Arrivato.xcodeproj` before committing; CI checks this.

Code is formatted with `swift-format`, which ships with Xcode. Before committing:

    xcrun swift-format format -i -r --configuration .swift-format Arrivato ArrivatoTests

CI fails when `xcrun swift-format lint --strict` reports anything.

The iOS Simulator does not report geofence entries. Real arrivals need an iPhone. In Debug builds, swipe a stop to the right and choose "Simulate arrival" to start a ride by hand.

## Branches

Development is trunk-based.

- `main` is always releasable and is protected: no direct pushes, no force pushes.
- Work happens on short-lived branches named `feat/…`, `fix/…`, `chore/…` or `docs/…`.
- Every change reaches `main` through a pull request that passes CI, merged as one squashed commit.
- Releases are tags named `vX.Y.Z`, created when a release pull request is merged. See [Releasing](#releasing).

GitHub enforces this with two rulesets, kept in `.github/rulesets/`: nobody,
the owner included, can push to `main`, merge without the required checks, or
move a release tag. [docs/repository-settings.md](docs/repository-settings.md)
lists every setting and its state; `mise run settings:check` reports it live.

## Continuous integration

`.github/workflows/ci.yml` runs on every pull request and on `main`:

- **Detect changes** sorts the changed files, so a change to the documentation
  does not start the macOS job.
- **Build and test** (macOS, Xcode 27.2) checks the project file and the
  formatting, builds, runs the unit and integration tests, reports code
  coverage in the job summary and fails on Swift warnings.
- **UI tests** (macOS) drives the app in the simulator. It runs when a screen
  or the UI tests change, and on `main`.
- **Repository checks** (Linux) scans the full history for secrets, checks
  that the pull request's commits are signed and carry no private email,
  checks the links between the Markdown files, and runs actionlint and zizmor
  when a workflow changes. When the website changes it builds it, checks its
  stylesheet, and checks the links and anchors of the built pages.
- **Required checks** is the single check the branch rules require. It reports
  even when the other jobs were skipped.

Dependabot checks the GitHub Actions once a month, waits a week after a
release, and bundles updates into at most two pull requests. Security updates
for Swift packages, once there are any, are separate and arrive as soon as a
fix exists. Actions are pinned to a commit, for which GitHub raises no
security alerts, so a fixed action arrives with the monthly check.


### Security checks on GitHub

Besides CI, GitHub scans every push for secrets and blocks one that contains a
known kind of secret, CodeQL analyses the workflows and scripts, and the
OpenSSF Scorecard rates the repository's practices once a week.

A release workflow (archive, sign, upload to App Store Connect) comes later.
Until then the owner archives and uploads from their own Mac. How signing is
set up is in [docs/engineering.md](docs/engineering.md).

## Commits and pull requests

- Commits on `main` must be signed. Squash merges made on github.com are signed by GitHub.
- Commits pushed to a branch of this repository must be signed and use a GitHub no-reply email; CI checks both. A pull request from a fork needs neither: it is squashed into one commit that GitHub signs.
- The pull request title becomes the commit on `main`, and the changelog and the next version are worked out from it. Write it as `type(scope): emoji description`, for example `feat(search): ✨ find stops by name` or `fix: 🐛 keep the pin when the name changes`. The scope is optional and there is no full stop at the end. `scripts/check-title.sh` lists the types and the emoji; a check on the pull request and a git hook on your commits use it.
- A change that breaks something for people who use the app gets a `!` before the colon: `feat!: 💥 require iOS 18`.
- Keep pull requests small and about one thing.
- Add or update tests for logic that does not need a phone to run (see `ArrivatoTests/` and [docs/testing.md](docs/testing.md)). A change to how a ride, a notification or stop monitoring behaves comes with a test.
- For visible changes, attach screenshots in light and dark mode and at a large text size.
- No new dependencies without discussion first.
- A change that makes a page of the documentation wrong updates that page. A decision that shapes the app gets a record in [docs/decisions/](docs/decisions/README.md). [docs/README.md](docs/README.md) lists the pages.

## The website

The website for people who use the app is in `site/`: Markdown pages under `site/content/`, built by [Hugo](https://gohugo.io) from the layouts in `site/layouts/` and one stylesheet, `site/assets/css/site.css`. There is no theme and no script. `mise run site:serve` shows it at <http://localhost:1313/Arrivato/> and rebuilds as you edit; `mise run site:build` builds it once, as CI does. Merging to `main` publishes it to GitHub Pages (`.github/workflows/site.yml`), and the last job of that workflow asks the public address for the new version and its main pages.

Before you push a change to the website, `mise run site:check` builds it strictly (a warning from Hugo stops it) and checks the built pages: every link between the pages and every `#heading` leads somewhere, there is no script, and nothing is loaded from another server. `mise run lint:site` checks the stylesheet with [Biome](https://biomejs.dev), and `mise run format:site` formats it; the commit hook runs the check on a stylesheet you stage.

A change to a screen, a label or the timing of an alert updates the help page that describes it. The site loads nothing from other servers; keep it that way. Its look is a transit line with stops on it and one amber stop, as in the mark; the comment at the top of the stylesheet describes it.

## Releasing

`mise run changelog` shows what the next release would contain and its version; `mise run changelog:appstore` drafts the App Store "What's New" text from it. `mise run release` opens the release pull request; merging it creates the tag and the GitHub Release. The details and the reasons are in [docs/releasing.md](docs/releasing.md).

## Privacy rule

If a change makes anything leave the phone, say so in the pull request and update [PRIVACY.md](PRIVACY.md). Changes that add analytics, accounts, ads or a server will not be accepted.

## Reporting problems

Use the issue templates. For security problems see [SECURITY.md](SECURITY.md).
