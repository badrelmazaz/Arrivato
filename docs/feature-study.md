# Arrivato feature study (summary)

Researched on 6 December 2026. This is the short version kept with the code. It records which features were judged worth building, in what order, and the platform facts behind that order. Treat it as a proposal until the open questions at the end are answered.

## Bottom line

Arrivato should compete on one promise: an alert you can trust without watching your phone, from an app that provably keeps your location to itself. Of nine dedicated iOS stop-alarm apps checked, none showed more than 25 ratings on the US App Store, all charge money, and none is open source.

## Ranked features

Value and effort are judgement calls. Effort S is a few days, M one to two weeks, L a month or more.

| # | Feature | What the rider gets | Value | Effort | Release |
| --- | --- | --- | --- | --- | --- |
| 1 | Honest status and ride receipt | An "Armed" badge shown only when the alert can really fire; after a ride, "Alerted 640 m before Centrum" | High | S | 1.0 |
| 2 | Accessibility pack | VoiceOver and Voice Control throughout, text to 200%, spoken "approaching your stop", distinct haptics, nothing told by colour alone | High | M | 1.0 |
| 3 | Time-based warning | "Warn me 2 minutes before", computed from live speed, beside the distance slider | High | M | 1.0 |
| 4 | Missed-stop and wrong-way warning | "You passed Centrum" instead of silence | Medium | S | 1.0 |
| 5 | Trust page | One screen listing everything that leaves the phone, with a link to the source | Medium | S | 1.0 |
| 6 | Languages | Polish and English at launch | Medium | S | 1.0 |
| 7 | Visual polish | Liquid Glass by the book, layered icon, a colour per transport type, well-made tones | Medium | M | 1.0 |
| 8 | Ride Live Activity | Stop name, distance and progress on the Lock Screen, Dynamic Island and Watch | High | M | 1.1 |
| 9 | One-tap start | Start a ride from Control Center, the Action button, Siri or Shortcuts | High | S | 1.1 |
| 10 | Usual-time ride card | The ride card appears by itself at commute time; only stops inside their window use a region slot | High | M | 1.1 |
| 11 | Round trips | Home and Work as a pair | Medium | S | 1.1 |
| 12 | Widgets | Next usual ride, saved stops, armed status | Medium | S | 1.1 |
| 13 | Loud mode | AlarmKit alarm through the silent switch and Focus, per stop | High | M | 1.2 |
| 14 | Quiet mode | Sound only in headphones, taps on the wrist | High | M | 1.2 |
| 15 | Signal-lost safety net | Says when position is lost, alerts at the estimated arrival time | High | M | 1.2 |
| 16 | Hold-to-dismiss and escalation | Wrist, then headphones, then speaker; optional two-second hold | Medium | S | 1.2 |
| 17 | Open stop data | Search in any language with real transport type and lines | Medium | M | 2.0 |
| 18 | Line-aware rides | Pick a line, see "2 stops left", alert one stop before | High | L | 2.0 |
| 19 | Apple Watch app | Start rides from the wrist, complication, custom haptics | Medium | L | 2.0 |
| 20 | Multi-leg rides | Transfer alerts along a saved route | Medium | L | Later |
| 21 | Underground station counting | Count stations with motion sensors when GPS is gone | High | L | Research |
| 22 | Routine suggestions | After three similar rides, offer to save the routine | Low | M | Later |
| 23 | Share arrival | "5 minutes from Centrum" through the share sheet | Low | S | Later |
| 24 | iCloud sync | Saved stops on a new phone | Low | M | Later |

Not planned: a CarPlay app, sleep detection, accounts, a server, ads, subscriptions.

## Roadmap and gates

| Release | Theme | Ships when |
| --- | --- | --- |
| 1.0 | Trustworthy: the App Store launch | Alerts fire on real tram, metro and train rides |
| 1.1 | Glanceable: the ride without the app | A ride starts from Control Center with the app closed |
| 1.2 | Unmissable: loud, quiet and safe | An AlarmKit alarm rings from a geofence on a locked phone |
| 2.0 | Line-aware: knows the line you ride | An open stop data source is chosen and credited |

## Platform facts behind the order

- A Live Activity can start without the app in the foreground only through a `LiveActivityIntent` (control, Action button, Siri, Shortcuts), a scheduled start date, or a push. A geofence event alone cannot start one. Source: [Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities).
- AlarmKit (iOS 26 and later) breaks through the silent switch and Focus. Alarms are time-based, so one must be scheduled when the geofence fires; Apple does not document scheduling from the background. Source: [WWDC25 session 230](https://developer.apple.com/wwdc25/230).
- Developers report AlarmKit alarms firing late on iOS 26.0 through the 27.0 release candidate. Loud mode must always send the normal notification as well. Source: [Apple Developer Forums](https://developer.apple.com/forums/thread/846063).
- Building with the iOS 27 SDK removes the Liquid Glass opt-out. Apple asks for glass on the navigation layer only. Source: [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass).
- Transitous, a community transit routing service, requires clients to be open source and non-commercial, to send an identifying User-Agent, and to credit sources. Source: [Transitous API](https://transitous.org/api/).

## Open questions

- Minimum iOS version: 17, or 26 for AlarmKit?
- Is an opt-in loud mode welcome once a real-iPhone test shows it works from a geofence?
- Is a request to Transitous or OpenStreetMap acceptable for better search and line-aware rides?
- Is a native Apple Watch app worth about a month of work?
- Launch languages beyond Polish and English?
- Tip jar: yes or no?
