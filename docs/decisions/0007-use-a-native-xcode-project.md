---
status: accepted
date: 2026-12-05
decision-makers: Badr El Mazaz
---

# Use a native Xcode project

Written on 9 December 2026 for a decision made on 5 December 2026. The alternatives are listed as they are understood now.

## Context and problem

An Xcode project file used to be a common source of merge conflicts, because every added file changed it. Many projects therefore generate it from a short description with a tool such as XcodeGen. The first scaffold of Arrivato did so, with a `project.yml`.

## Options considered

- A native Xcode 27.2 project with synchronized folders, kept in the repository
- XcodeGen: `project.yml` in the repository, the project generated from it

## Decision

Chosen: the native project. With synchronized folders, a file added under `Arrivato/` or `ArrivatoTests/` joins its target without touching the project file, which removes the reason for a generator. Xcode 27.2 also stores the project in a readable format and ships `xcrun xcodeproj` to edit it and `xcrun xcprojformatter` to keep it in canonical form.

### Consequences

- Good: no extra tool to install; opening the project is `open Arrivato.xcodeproj`.
- Good: pull requests rarely touch the project file.
- Bad: the project needs Xcode 27.2 or later. `.xcode-version` records it and CI fails on a different version.
- Bad: the project file must not be edited by hand. CI checks that it is in canonical form.
- Bad: tools that expect the older project format do not understand it yet. CodeQL's automatic Swift build is one; see [engineering.md](../engineering.md).

## More information

`AGENTS.md` has the commands for changing the project file.
