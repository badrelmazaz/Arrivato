---
status: accepted
date: 2026-12-06
decision-makers: Badr El Mazaz
---

# License under MPL-2.0

Written on 9 December 2026 for a decision made on 6 December 2026. The alternatives are listed as they are understood now.

## Context and problem

Arrivato is open source and is meant to be distributed through the App Store. The license should keep improvements to Arrivato open, and must not stand in the way of App Store distribution.

## Options considered

- Mozilla Public License 2.0
- MIT
- GNU General Public License 3.0

## Decision

Chosen: MPL-2.0. Changes to Arrivato's own files must stay open under the same license, while the code may be used and combined with other code, also in other apps.

MIT would allow a closed copy of the app to be sold with no obligation to share changes. The GPL's terms are widely read as conflicting with the App Store's terms of distribution, which would put the app's place in the store at risk.

### Consequences

- Good: improvements to these files come back, file by file, without the license reaching into code that merely uses them.
- Good: no conflict with App Store distribution.
- Bad: each new Swift file needs the MPL header.
- Bad: GPL-licensed code cannot be copied in.

## More information

[LICENSE](../../LICENSE) has the text. [CONTRIBUTING.md](../../CONTRIBUTING.md) says contributions are under the same license.
