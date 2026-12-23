# Working on Arrivato

Guidance for coding agents and new contributors. Human-facing detail is in [CONTRIBUTING.md](CONTRIBUTING.md); [docs/README.md](docs/README.md) lists every other page. Why the app works the way it does is in [docs/decisions/](docs/decisions/README.md), and tool choices are explained in [docs/engineering.md](docs/engineering.md).

This file is the only instruction file in the repository. Agents that follow the AGENTS.md convention read it as it is; Claude Code reads it from version 2.1.277. Do not add a `CLAUDE.md` next to it: Claude Code would then read that file instead of this one.

## What this is

A SwiftUI iOS app that reminds you to get off at your stop. No account, no server, no tracking: everything stays on the phone. iOS 17 minimum, Swift 5 language mode, Xcode 27.2.

## Commands

| Task | Command |
| --- | --- |
| Install tools and git hooks | `mise run setup` |
| Build | `mise run build` |
| Unit and integration tests, with coverage | `mise run test`, then `mise run coverage` (one class: `mise run test ArrivatoTests/ArrivalDeciderTests`) |
| UI tests | `mise run test:ui` |
| Lint (format, project file, shell and Python scripts, workflows, links in the docs, the website's stylesheet) | `mise run lint` (the docs alone: `mise run lint:docs`; the Python scripts alone: `mise run lint:python`) |
| Format the Swift sources and the Python scripts | `mise run format` |
| Scan history for secrets | `mise run secrets` |
| Build the website, or watch it while editing | `mise run site:build`, `mise run site:serve` |
| Check the built website, or format its stylesheet | `mise run site:check`, `mise run format:site` |
| Preview the next release, or draft its App Store text | `mise run changelog`, `mise run changelog:appstore` |
| Open the release pull request | `mise run release` (the owner's call) |
| The CI checks that run on a Mac | `mise run ci` |

`mise tasks` lists them all. The tasks are defined in `mise.toml` and are plain `xcodebuild` and `xcrun` calls. Needs mise 2026.12 or newer.

## Layout

- `Arrivato/Models/`: `Stop` (SwiftData), `TransportKind`, and pure logic with no system dependencies: `ArrivalDecider` (when to alert), `AlertDemo` (demo timing), `AlertReadiness` (settings checklist), `PermissionFlow` (which permission to ask for next), `PermissionCard` (which permission the card on the stop list asks for), `WatchStatus` (whether the list may say "You can doze off"), `RideProgress` (how far along the track the stop is), `AlertDistance` (the scale of the distance slider).
- `Arrivato/Services/`: `StopMonitor` (geofences), `RideTracker` (one active ride: location, alerts), `Notifier` (local notifications), `StopSearch` (MapKit search). The first three reach the system through `RegionWatcher`, `LocationFeed` and `NotificationClient`, so tests can stand in for it.
- `Arrivato/Views/`: SwiftUI screens. `TrackMark` draws the logo as the ride: its geometry is the one in `assets/README.md`, and the dot is the stop coming closer. The full-screen colour fields and their buttons are in `SceneStyle`.
- `ArrivatoTests/`: unit and integration tests. Services are tested through stand-ins for notifications, location, geofences and the clock (`Support/TestDoubles.swift`). New tests use Swift Testing.
- `ArrivatoUITests/`: a few UI tests that drive the app in the simulator. `Arrivato/UITestMode.swift` gives them an empty store and a fixed search answer.
- `site/`: the website for people who use the app, built by Hugo. There is no theme: the layouts are in `site/layouts/` and the one stylesheet is `site/assets/css/site.css`, with no script. Pages are Markdown under `site/content/`; the words of the home page are in `site/content/_index.md`. The privacy page and the "What's new" page show `PRIVACY.md` and `CHANGELOG.md` from the top of the repository; edit those, not copies.
- What is and is not tested: [docs/testing.md](docs/testing.md).
- The Xcode project uses synchronized folders: a file added under `Arrivato/` or `ArrivatoTests/` joins its target automatically. Do not hand-edit `project.xcproj`; use `xcrun xcodeproj` and run `xcrun xcprojformatter --update Arrivato.xcodeproj`.

## Rules

- **Privacy first.** Nothing may leave the phone unless PRIVACY.md says so. No analytics, accounts, ads or servers.
- **Pull requests only.** Never push to `main`. Work on a `feat/`, `fix/`, `chore/` or `docs/` branch.
- **Signed commits** with a GitHub no-reply email. Do not change the signing or email configuration. If signing fails, stop and ask the owner; do not commit unsigned.
- **Commit at each meaningful checkpoint**, one topic per commit, with a `type(scope): emoji description` message, for example `fix(alerts): 🐛 stop repeating after Got it`. `scripts/check-title.sh` has the types and the emoji.
- **The website follows the same privacy rule.** It loads nothing from other servers: no fonts, scripts, images or analytics from another host. A file that is needed is copied in with its source, licence and checksum, as the typeface is in `site/assets/fonts/`.
- **Help pages describe the app as it is.** A change to a screen, a label or an alert's timing updates the page under `site/content/help/` in the same pull request.
- **No secrets** in the repository, in commit messages or in logs.
- **No new dependencies** without the owner's agreement. The app has none. The website has one: its typeface, Jost, in `site/assets/fonts/`.
- **Research before deciding.** Before adopting a tool or API, check its current documentation and release state. Read the records in `docs/decisions/` before proposing a different approach to something they cover. Record a decision about the app as a new file there, and a choice of development tool in `docs/engineering.md`.
- Put pure logic in `Models/` and cover it with unit tests. Keep SwiftUI views thin. A change to a service comes with a test that drives it through the stand-ins.
- Never put the repository inside an iCloud-synced folder; iCloud creates conflict copies ("name 2.swift") that end up in the build.

## Every pull request

Do this for each pull request as soon as it is ready, without being asked:

1. Push the branch and open the pull request with a clear description. The title is `type(scope): emoji description`; it becomes the commit on `main` and a line in the changelog, and its type decides the next version.
2. Review the full diff against `main` independently: correctness, security, tests, documentation, and anything that should not be public (emails, local paths, device identifiers). Post the findings as one comment on the pull request.
3. Fix what the review found, failing checks and conflicts, with signed commits. Say briefly in a comment what changed.
4. Stop when CI is green, there are no conflicts and no open findings. Do not approve it. Merge only when the owner asks for that pull request to be merged.
5. Tell the owner it is ready to merge, with the link.

## Things that surprise people

- The iOS Simulator does not report geofence entries. In Debug builds, swipe a stop right and choose "Simulate arrival".
- `CLMonitor` names must be alphanumeric.
- Changing a pull request's base branch does not re-run CI. Push a commit or re-run the checks afterwards, so they reflect the new base.
- Creating a `CLServiceSession` shows the location prompt, so it is only created once permission is granted.
