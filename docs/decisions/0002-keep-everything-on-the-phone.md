---
status: accepted
date: 2026-12-05
decision-makers: Badr El Mazaz
---

# Keep everything on the phone

Written on 9 December 2026 for a decision made when the project started. The alternatives are listed as they are understood now.

## Context and problem

Arrivato has to know where you are and where you get off. Location history and regular journeys are among the most sensitive things a phone knows. The app is free and open source, with no income to pay for a server or for looking after other people's data.

## Options considered

- Everything on the phone: no account, no server, no analytics
- An account with sync between devices
- A server that watches the journey and sends push notifications
- On-device only, but with crash and usage analytics

## Decision

Chosen: everything on the phone. Stops, schedules and settings are stored only on the device, location is used only on the device, and the app makes no network requests of its own.

What the app needs can be done by iOS on the device, as [0003](0003-detect-arrival-with-geofences.md) describes, so a server would add cost and risk without adding a feature the first version needs. With no data collected there is nothing to leak, to secure or to explain.

### Consequences

- Good: the privacy policy is a few sentences, and anyone can check it against the code.
- Good: nothing to host or pay for, and the app keeps working if the project stops.
- Bad: no sync between devices.
- Bad: no crash or usage numbers. Problems are learned about only from issue reports and from testing by hand.
- Bad: features that need a push from outside, such as starting a Live Activity when a geofence fires, are out of reach.

## More information

The rule is enforced in review: [CONTRIBUTING.md](../../CONTRIBUTING.md) says a change that makes anything leave the phone must say so and update [PRIVACY.md](../../PRIVACY.md), and that analytics, accounts, ads or a server are not accepted. The one outside party so far is Apple Maps, for the map and for stop search; see [0004](0004-find-stops-with-apple-maps-search.md).
