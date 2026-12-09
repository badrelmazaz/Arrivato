# Decision records

One file per decision that shaped Arrivato: what was chosen, what else was on the table, and what follows from it. They explain why the app is the way it is, so a later change starts from the reasons and not from a guess.

| No. | Decision | Status | Decided |
| --- | --- | --- | --- |
| [0001](0001-record-decisions-in-markdown.md) | Record decisions in Markdown, one file each | Accepted | 9 December 2026 |
| [0002](0002-keep-everything-on-the-phone.md) | Keep everything on the phone | Accepted | 5 December 2026 |
| [0003](0003-detect-arrival-with-geofences.md) | Detect arrival with `CLMonitor` geofences | Accepted | 5 December 2026 |
| [0004](0004-find-stops-with-apple-maps-search.md) | Find stops with Apple Maps search | Accepted | 6 December 2026 |
| [0005](0005-alert-in-two-steps-and-repeat.md) | Alert in two steps and repeat until answered | Accepted | 6 December 2026 |
| [0006](0006-license-under-mpl-2-0.md) | License under MPL-2.0 | Accepted | 6 December 2026 |
| [0007](0007-use-a-native-xcode-project.md) | Use a native Xcode project | Accepted | 5 December 2026 |

Records 0002 to 0007 were written on 9 December 2026 for decisions made earlier. Each says so, and lists the alternatives as they are understood now.

## Adding one

1. Copy [adr-template.md](adr-template.md) to `NNNN-short-title-with-dashes.md`, using the next free number.
2. Fill it in. Keep it to what a newcomer needs: the problem, the options that were really considered, the choice and what it costs.
3. Add a row to the table above, in the same pull request as the change it explains.

A record is not rewritten when the decision changes. Write a new record, and set the old one's status to `superseded by NNNN`.

Choices of development tools (formatter, hooks, CI) are in [../engineering.md](../engineering.md), which predates this folder. A section moves here when it next changes.

The format follows the minimal [MADR 4.0](https://adr.github.io/madr/) template, a plain Markdown file, with shorter headings. There is no tool to install.
