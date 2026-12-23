# Testing

What is tested, how, and what is not. Numbers measured on 22 December 2026 with Xcode 27.3 on an iPhone simulator.

## Where it started

28 XCTest tests covered the pure logic: when to alert (`ArrivalDecider`), schedules (`Stop.isActive`), the demo timing and the readiness checklist. Line coverage of the app was 24.5 % (762 of 3,116 lines). Nothing exercised a ride from start to end, notifications (9 %), stop monitoring, search (0 %), transport kinds (0 %) or any screen's behaviour.

## What there is now

| Layer | Tests | What they prove |
| --- | --- | --- |
| Unit | 72 | Alert decisions, schedules, demo timing, readiness rows, the answer to "can I doze off?", how far along a ride is, the scale of the distance slider, transport kinds and their name guessing, how a search result becomes a stop |
| Integration | 78 | Stops saved to and read from a SwiftData store in memory; every notification the app schedules, replaces and removes; a whole ride with positions and time fed by hand, including snooze, passing the stop, a late wake-up after iOS suspended the app, the demo, and the buttons on the notification; saved stops turned into watched circles (20-circle limit, removal, updates) and circle events turned into rides (schedule and the ten minutes before it, ten-minute cooldown) |
| UI | 7 | The app driven in the simulator: welcome screen, adding a stop from search, a search with no match, renaming, switching a stop off in the list, deleting, opening "Try the alert" |

Line coverage of the app is 29.5 % (1,344 of 4,551 lines). It was 36.8 % before the screens were redrawn: more lines are covered, but most new ones draw screens, which these tests do not open. By area:

| Area | Coverage |
| --- | --- |
| Alert logic (`ArrivalDecider`, `AlertDemo`, `TransportKind`, `AlertDistance`, `RideProgress`, `WatchStatus`) | 100 % |
| `Stop` | 97 % |
| `Notifier` | 96 % |
| `StopMonitor` | 76 % |
| `RideTracker` | 90 % |
| `AlertReadiness` | 90 % |
| `StopSearch` | 12 % |
| Screens (`Views/`) | 0 to 97 %, from being launched as the test host only |

The coverage number comes from the unit and integration tests. UI tests run without coverage: they are there to prove the paths work, and measuring them would roughly double their time.

## How the services are tested without a phone

`RideTracker`, `Notifier` and `StopMonitor` reach the system through three small protocols:

- `NotificationClient`: add, remove pending, remove delivered, list delivered. The app uses `UNUserNotificationCenter`.
- `LocationFeed`: start, stop, and a callback per position. The app uses `CLLocationManager`.
- `RegionWatcher`: watch a circle, stop watching, and a stream of entries and exits. The app uses `CLMonitor`.

`RideTracker` also takes the current time from outside. The app passes nothing and gets the system; tests pass stand-ins from `ArrivatoTests/Support/TestDoubles.swift`. The notification stand-in behaves like the system: it holds a request until it is due and then lists it as delivered, so a test can move the clock and see what the user would have on screen.

## UI tests

`ArrivatoUITests` launches the app with `-uiTesting`. In Debug builds only, that argument makes the app start with an empty store in memory and makes search answer from a fixed list instead of Apple Maps (`Arrivato/UITestMode.swift`). The tests need no network and never meet a permission prompt.

They find controls by what is on screen ("Add stop", "Save"), which is also what VoiceOver reads. A wording change therefore breaks a test; update the test in the same pull request.

## Running

| Command | What runs | Time |
| --- | --- | --- |
| `mise run test` | Unit and integration tests, random order, with coverage | under a minute after the build |
| `mise run coverage` | Coverage table of the last `mise run test` | instant |
| `mise run test:ui` | UI tests | about two minutes |

The two sets are separate test plans of the shared `Arrivato` scheme: `Arrivato.xctestplan` and `ArrivatoUI.xctestplan`. In Xcode, pick the plan under Product > Test Plan. CI runs the unit and integration tests on every pull request that changes code and prints the coverage table in the job summary. The UI tests run in their own job when a screen, the app's start-up or the UI tests themselves change, and on every code change that reaches `main`; a failed UI test is tried once more. They are kept off other pull requests because GitHub's macOS runners need about twelve minutes for them.

New tests are written with Swift Testing (`@Test`, `#expect`). The 28 older ones are XCTest and run alongside; they are converted when they are next touched. UI tests are XCTest, which XCUITest requires.

## What is not tested, and why

| Gap | Reason | What would close it |
| --- | --- | --- |
| A geofence firing and the app starting in the background | The iOS Simulator does not report geofence entries | A manual check on an iPhone before each release |
| Sound, haptics, Time Sensitive breaking through a Focus | Not observable in the simulator | The same manual check |
| "Got it" and "Snooze" tapped on a real notification | XCUITest cannot reliably drive notification actions; the handler behind them is tested | Manual check |
| Live Apple Maps search and the as-you-type suggestions | `MKLocalSearchCompletion` cannot be created in a test, and results depend on the network | A protocol in front of the two completers |
| `AlertReadiness.current`, the system-facing halves of the three protocols | Thin calls into the system with no logic | Covered by use on a device |
| Distance and time formatting | They follow the device's region, and take no locale parameter | A locale parameter on `DistanceFormat` and `ScheduleFormat` |
| Screens beyond the seven UI paths, Dynamic Type, dark mode | Snapshot tests were considered and left out: they need a third-party package and break on every OS update | Looked at by hand when a screen changes. `-uiTesting -sampleStops` opens a Debug build with made-up stops for this and for screenshots |
| Permission prompts | System alerts, which the tests avoid | Manual check on a clean install |
