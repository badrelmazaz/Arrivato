---
status: accepted
date: 2026-12-09
decision-makers: Badr El Mazaz
---

# Record decisions in Markdown, one file each

## Context and problem

Choices about development tools are written down in [engineering.md](../engineering.md), one section per tool. The choices that shape the app itself were not written down in the repository: why arrival is detected with geofences, why stop search uses Apple Maps, why the license is MPL-2.0. A contributor or a coding agent could only guess at the reasons, and a guess leads to reopening settled questions or to quietly undoing them.

## Options considered

- Keep one long page and add the app decisions to it
- One Markdown file per decision, after the MADR 4.0 template
- Architecture decision records with a tool such as adr-tools or Log4brains
- GitHub Discussions or issues as the record

## Decision

Chosen: one Markdown file per decision in `docs/decisions/`, after the minimal [MADR 4.0](https://adr.github.io/madr/) template with shorter headings, and with no tool.

A file per decision keeps its date and can be marked as superseded without rewriting history, which a section on a shared page cannot. MADR is a template, so there is nothing to install or keep up to date. Tools that generate a website from the records solve a problem a project with a handful of records does not have. Discussions and issues are not in the repository, so they do not travel with a clone and are not in front of an agent working on the code.

### Consequences

- Good: the reasons are next to the code and are reviewed in the same pull request as the change.
- Good: `AGENTS.md` can point agents at one folder before they propose a different approach.
- Bad: there are two places for decisions: this folder for the app, and `engineering.md` for development tools.
- Bad: records written after the fact, as 0002 to 0007 are, hold what is still known and not the full discussion.

## More information

The study behind this choice compared current documentation tooling in December 2026. [README.md](README.md) in this folder says how to add a record.
