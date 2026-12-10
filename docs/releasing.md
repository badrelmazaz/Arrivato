# Releasing

How a version of Arrivato is numbered, written up and published. Nearly all of it is automatic; a release takes one command and one merge.

## The rules behind it

- **Versions** follow [Semantic Versioning](https://semver.org): `MAJOR.MINOR.PATCH`. The version is the `MARKETING_VERSION` build setting in the Xcode project and the tag `vMAJOR.MINOR.PATCH`.
- **Commits on `main`** are squashed pull requests, and each one's subject is the pull request title: `type(scope): emoji description`. The part before the colon is [Conventional Commits](https://www.conventionalcommits.org); the emoji is a [gitmoji](https://gitmoji.dev). A check on every pull request enforces it (`scripts/check-title.sh` has the list).
- **The type decides the version step:**

  | Since the last release there is | While the version is 0.x | From 1.0 on |
  | --- | --- | --- |
  | a breaking change (`!` before the colon, or a `BREAKING CHANGE:` paragraph in a commit message) | minor: 0.3.1 → 0.4.0 | major: 1.3.1 → 2.0.0 |
  | a `feat` | minor: 0.3.1 → 0.4.0 | minor: 1.3.1 → 1.4.0 |
  | only `fix`, `perf` and the like | patch: 0.3.1 → 0.3.2 | patch: 1.3.1 → 1.3.2 |
  | only `docs`, `chore`, `ci`, `test`, `style`, `refactor`, `build` | no release | no release |

- **The changelog**, `CHANGELOG.md`, is written by [git-cliff](https://git-cliff.org) from those subjects (`cliff.toml`): one section per version, grouped as "Breaking", "New", "Fixed", "Faster" and "Reverted", each line linked to its pull request. Work on the project itself (`docs`, `chore`, `ci`, `test`, `style`, `refactor`, `build`) is left out, because the changelog is for people who use the app; a breaking change is always listed, whatever its type. Do not edit the file by hand.

## Making a release

1. See what it would be. This changes nothing:

       mise run changelog

2. On an up-to-date `main`, open the release pull request:

       mise run release

   It creates the branch `release/vX.Y.Z`, writes the version into the Xcode project, regenerates `CHANGELOG.md`, commits both as `chore(release): 🔖 vX.Y.Z` (signed with your key) and opens the pull request, with the release notes in its description.

3. Review and merge it like any other pull request. Merge nothing else into `main` in between: the release would then contain a change its changelog does not list, and step 4 refuses to publish. If that happens, close the pull request, delete its branch and run the command again.

4. The merge publishes it. The "Release" workflow sees the release commit on `main` and checks that it is what it says: it came from the branch `release/vX.Y.Z` of this repository, the Xcode project carries that version, `CHANGELOG.md` gained that version's section, and every change being released is listed in it. Then it creates the tag `vX.Y.Z` on that commit and a GitHub Release with that version's part of the changelog. A commit that only has a release-like title publishes nothing.

For the App Store, `mise run changelog:appstore` prints a plain-text draft of the "What's New in This Version" text: the features and fixes since the last release, without Markdown. Run it before step 2, while those changes still count as unreleased. App Store Connect asks for this text from the second version on and accepts up to 4000 characters. The lines are pull request titles, so reword them for people who use the app.

Once `CHANGELOG.md` exists, the website shows it on its "What's new" page, and a release publishes the site again.

If `mise run release` stops half-way (for example the pull request could not be opened), it says what to do: usually delete the branch `release/vX.Y.Z` here and on GitHub and run it again.

There is no first tag yet. The first run of `mise run release` proposes `v0.1.0` with everything so far.

## Build numbers

`CURRENT_PROJECT_VERSION`, the build number, stays `1` in the repository. A build that is uploaded to App Store Connect needs a number that only goes up; pass it when archiving rather than committing it, for example the number of commits on `main`:

    xcodebuild archive ... CURRENT_PROJECT_VERSION="$(git rev-list --count HEAD)"

There is no archive or upload step yet; this is the rule for when there is.

## Why it works this way

- **Why a pull request, and not a bot that releases on every merge?** `main` only accepts signed commits through pull requests, and Actions are not allowed to open pull requests here. A release pull request opened from your Mac is signed by you and goes through the same checks as any change.
- **Why does the workflow create the tag, and not you?** So that a release cannot be forgotten half-way: merging is the release. The tag points at a commit GitHub verified. The workflow's job is the only one in this repository with write access to its contents, and it installs its tools fresh, checked against the lockfile.
- **What protects a published release?** Tags named `v*` cannot be moved or deleted by anyone (a ruleset), and immutable releases, switched on by `scripts/github-settings.py`, lock a published release's tag and files. Because of both, a wrong release cannot be taken back, only followed by a new one.
- The alternatives that were looked at are in [engineering.md](engineering.md).
