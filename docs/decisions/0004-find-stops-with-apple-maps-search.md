---
status: accepted
date: 2026-12-06
decision-makers: Badr El Mazaz
---

# Find stops with Apple Maps search

Written on 9 December 2026 for a decision made on 6 December 2026. The alternatives are listed as they are understood now.

## Context and problem

Placing a pin on a map by hand is slow and imprecise. People expect to type the name of their stop and pick it from a list. That needs a source of public transport stops, and the app is meant to make no network requests of its own ([0002](0002-keep-everything-on-the-phone.md)).

## Options considered

- Apple Maps search through MapKit, public transport places first
- OpenStreetMap data through the Overpass API
- Open timetable data (GTFS feeds, or a service such as Transitous)
- No search: the map pin only

## Decision

Chosen: MapKit search, with public transport places first. When none match, other places are offered, and a stop that search cannot find can still be placed on the map by hand.

MapKit needs no key, no account and no new third party: the map on screen already comes from Apple. Overpass and timetable services are run by volunteers with their own terms and availability, and each would be a second party that learns what people search for.

### Consequences

- Good: no key, no dependency, no service to run.
- Bad: search sends something off the phone: the text typed and the rough area go to Apple. Apple Maps, which also draws the map, is the one outside party, and [PRIVACY.md](../../PRIVACY.md) says so.
- Bad: Apple Maps finds stations by their local name. "Warszawa Centralna" is found; "Warsaw central" is not.
- Bad: MapKit does not say whether a place is a tram, metro, train or bus stop. For a public transport place the app guesses the kind from its name, and the person can change it; the kind also sets the default alert distance.
- Bad: the app knows a stop only as a point. It does not know lines or the order of stops, so it cannot say "three stops to go".

## More information

Open stop data stays an option for a later, line-aware version; see "Roadmap and gates" in [feature-study.md](../feature-study.md). `StopSearch` holds the MapKit search calls.
