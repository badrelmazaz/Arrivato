# Contributing to Arrivato

Thank you for your interest. Arrivato is a small, privacy-first app: no account, no server, no tracking. Changes that keep it that way are welcome.

## Licence

Arrivato is under the [Mozilla Public License 2.0](LICENSE). By contributing you agree that your contribution is under the same licence. New Swift files start with the MPL header found at the top of the existing ones.

## Build and test

You need a Mac with Xcode 27.2 or later.

    open Arrivato.xcodeproj

Run the unit tests in Xcode with Product > Test, or from Terminal:

    xcodebuild test -project Arrivato.xcodeproj -scheme Arrivato \
      -destination 'platform=iOS Simulator,name=iPhone 18 Pro'

The project uses synchronized folders: a file added under `Arrivato/` or `ArrivatoTests/` joins its target automatically, so pull requests rarely need to touch the project file. If you do change it, run `xcrun xcprojformatter --update Arrivato.xcodeproj` before committing; CI checks this.

The iOS Simulator does not report geofence entries. Real arrivals need an iPhone. In Debug builds, swipe a stop to the right and choose "Simulate arrival" to start a ride by hand.

## Branches

Development is trunk-based.

- `main` is always releasable and is protected: no direct pushes, no force pushes.
- Work happens on short-lived branches named `feat/…`, `fix/…`, `chore/…` or `docs/…`.
- Every change reaches `main` through a pull request that passes CI, merged as one squashed commit.
- Releases are signed tags named `vX.Y.Z`.

The rules for `main` and for release tags are kept in `.github/rulesets/`.
GitHub only enforces them on public repositories (or with a paid plan);
`scripts/apply-github-protection.sh` applies them.

## Commits and pull requests

- Commits on `main` must be signed. Squash merges made on github.com are signed by GitHub.
- The pull request title becomes the commit message on `main`. Write it as a short imperative sentence with a type in front, for example `feat: warn when the stop was passed` or `fix: keep the pin when the name changes`. Types: `feat`, `fix`, `docs`, `chore`, `ci`, `test`, `refactor`.
- Keep pull requests small and about one thing.
- Add or update unit tests for logic that does not need a phone to run (see `ArrivatoTests/`).
- For visible changes, attach screenshots in light and dark mode and at a large text size.
- No new dependencies without discussion first.

## Privacy rule

If a change makes anything leave the phone, say so in the pull request and update [PRIVACY.md](PRIVACY.md). Changes that add analytics, accounts, ads or a server will not be accepted.

## Reporting problems

Use the issue templates. For security problems see [SECURITY.md](SECURITY.md).
