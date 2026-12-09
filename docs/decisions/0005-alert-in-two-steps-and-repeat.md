---
status: accepted
date: 2026-12-06
decision-makers: Badr El Mazaz
---

# Alert in two steps and repeat until answered

Written on 9 December 2026 for a decision made on 6 December 2026. The alternatives are listed as they are understood now.

## Context and problem

One notification when the geofence is entered is easy to miss with the phone in a pocket, and it arrives either too early or too late: the geofence is wide and its entry is not reported at a precise moment ([0003](0003-detect-arrival-with-geofences.md)). The alert has to be hard to miss without special permissions from Apple.

## Options considered

- One notification on entering the geofence
- Two steps: a heads-up on entry, then "get off now" when the stop is close, repeated until answered
- An alarm with AlarmKit, which sounds through the silent switch and Focus
- A Live Activity that shows the distance on the Lock Screen
- Critical Alerts

## Decision

Chosen: two steps. Entering the geofence starts a ride and sends a "coming up" notification. The app then follows the precise location, and when the stop is close it sends "get off now" and repeats it until you tap "Got it", pass the stop, or the ride times out. If no trustworthy position arrives, as happens underground, "get off now" is sent at the estimated arrival time instead. Both are time-sensitive local notifications.

It works on iOS 17 with ordinary notification permission. AlarmKit needs iOS 26 and its alarms are set for a time, not for a place. A Live Activity cannot be started from the background by a geofence event alone. Critical Alerts need a special entitlement from Apple, which was not pursued.

### Consequences

- Good: the second alert is timed by real distance and speed, not by the edge of the geofence.
- Good: the rules are plain logic in `ArrivalDecider`, tested without a phone.
- Good: location is tracked only during a ride.
- Bad: whether the alert gets through depends on the phone's settings: notifications, sound and Time Sensitive. The app's readiness check shows what is off, and "Try the alert" lets people hear it beforehand.
- Bad: repeated notifications can pile up on the Lock Screen, so out-of-date ones have to be cleared.

## More information

`RideTracker` runs a ride; `ArrivalDecider` holds the distances, repeats and time limits. AlarmKit as an opt-in loud mode and a Live Activity started by hand are in [feature-study.md](../feature-study.md) for later versions.
