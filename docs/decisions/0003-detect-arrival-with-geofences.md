---
status: accepted
date: 2026-12-05
decision-makers: Badr El Mazaz
---

# Detect arrival with `CLMonitor` geofences

Written on 9 December 2026 for a decision made when the project started. The alternatives are listed as they are understood now.

## Context and problem

The app must notice that you are getting close to a saved stop while the phone is in your pocket and the app is closed. It must do so without draining the battery and without sending your location anywhere ([0002](0002-keep-everything-on-the-phone.md)).

## Options considered

- A circular geofence per stop with Core Location's `CLMonitor`
- Continuous location updates in the background for the whole day
- A server that follows the journey and sends a push notification
- Timetable-based alerts: "you usually arrive at 08:42"

## Decision

Chosen: a `CLMonitor` circular geofence for each enabled stop. iOS watches the regions itself and wakes the app when one is entered, even if the app is closed. Precise location is then tracked only during the ride that follows ([0005](0005-alert-in-two-steps-and-repeat.md)).

Continuous tracking would cost battery all day for something that matters a few minutes a day. A server is ruled out by 0002. A timetable cannot know that today's tram is late.

### Consequences

- Good: almost no battery use until a stop is near, and location stays on the device.
- Bad: iOS allows 20 monitored regions per app, so at most 20 stops are active at once.
- Bad: a geofence is not instant. Entry can be reported a minute or more late, so alert distances have to be generous, more so for fast trains.
- Bad: underground there is little or no GPS, so alerts depend on Wi-Fi and cell signal and may be late or missed.
- Bad: the permission "Always" is needed for the app to be woken, which is a lot to ask for. The app asks for "While Using" first and for "Always" in a second step.
- Bad: the iOS Simulator does not report geofence entries. Real arrivals can only be tested on an iPhone; Debug builds have a "Simulate arrival" action instead.

## More information

`StopMonitor` registers the regions and reaches Core Location through `RegionWatcher`, so tests can stand in for it. The limits on the number of stops, on lateness and underground are in the README for users, under "Known limits". [feature-study.md](../feature-study.md) lists later ideas that work around them, such as a time-based warning.
