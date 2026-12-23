<p align="center">
  <img src="assets/logo.svg" width="112" height="112" alt="The Arrivato app icon: a white letter A on teal, with an amber dot for its crossbar">
</p>

<h1 align="center">Arrivato</h1>

<p align="center">
  <strong>Doze off. Get off on time.</strong><br>
  A free, open-source iOS app that warns you before your stop.
</p>

<p align="center">
  <a href="https://badrelmazaz.github.io/Arrivato/">Website and help</a> ·
  <a href="PRIVACY.md">Privacy</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

<p align="center">
  <a href="https://github.com/badrelmazaz/Arrivato/actions/workflows/ci.yml"><img src="https://github.com/badrelmazaz/Arrivato/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://scorecard.dev/viewer/?uri=github.com/badrelmazaz/Arrivato"><img src="https://api.securityscorecards.dev/projects/github.com/badrelmazaz/Arrivato/badge" alt="OpenSSF Scorecard"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MPL%202.0-blue" alt="Licence: MPL 2.0"></a>
</p>

<p align="center">
  <img src="assets/screenshots/stops.png" width="250" alt="The list of saved stops, each with the icon and colour of its kind of transport, its alert distance and a switch">
  <img src="assets/screenshots/new-stop.png" width="250" alt="A new stop: a map with the alert circle around the pin, its name, the kind of transport and the alert distance">
  <img src="assets/screenshots/get-off-now.png" width="250" alt="The Get off now alert for Central Station over the whole screen, with a large Got it button and Snooze 1 min">
</p>

Save the stops where you get off the tram, metro, train or bus. When you get
close, Arrivato tells you, even if the app is closed and the phone is in your
pocket.

## What it does

- **Finds your stop by name**, or lets you drop a pin on the map when search
  does not know it.
- **Warns you twice**: a heads-up when your stop is coming up, then "Get off
  now", which repeats until you tap "Got it".
- **Fits the ride**: a longer warning distance for fast trains, a shorter one
  for trams and buses, and optionally only on the days and at the times you
  usually travel.
- **Lets you try it first**: "Try the alert" plays both steps with the real
  sound and notifications, no travel needed, and checks that the phone is set
  up so the alert can get through.
- **Designed for everyone**: the largest text sizes, VoiceOver, dark mode, and
  colour that is never the only signal.

## Private by design

No account, no server, no tracking. Your stops and your location stay on your
phone. iOS watches for your stops, and the app follows your position only
during a ride, from the moment you get near your stop until you get off. The
only thing sent anywhere is a search for a stop by name, which Apple Maps
answers. [PRIVACY.md](PRIVACY.md) has the details, and help and support are on
the [website](https://badrelmazaz.github.io/Arrivato/).

## Status

An early version, not on the App Store yet. It builds and runs in the iOS
Simulator, but has not been tested on a real iPhone yet.

## Build

Requires a Mac with Xcode 27.2 or later, and iOS 17 or later on the device.

    open Arrivato.xcodeproj

To run on a real iPhone, give the build your own development team: copy
`Config/Local.xcconfig.example` to `Config/Local.xcconfig` and put your team ID
in it. That file is ignored by git, so no team ID ends up in the repository. If
you are not the owner, also change the bundle identifier of the three targets
to one of your own, because `io.github.badrelmazaz.arrivato` is registered to
the owner's team. Simulator builds need neither.

Arrivals need a real device: the iOS 27.2 simulator does not report geofence
entries (region monitoring is unavailable there). In Debug builds, swipe a stop
to the right and choose "Simulate arrival" to start a ride by hand, then move
the simulated location with `xcrun simctl location`.

The project uses synchronized folders, so any file added under `Arrivato/`
is part of the app target automatically.

Run the unit tests in Xcode with Product > Test, or from Terminal:

    xcodebuild test -project Arrivato.xcodeproj -scheme Arrivato \
      -destination 'platform=iOS Simulator,name=iPhone 18 Pro'

## How it works

- Stops are found by name with Apple Maps search (MapKit), public transport
  places first. No other service, account, or key is involved. A stop that
  search cannot find can be placed on the map by hand.
- `Stop` (SwiftData) holds a name, coordinate, kind of transport, alert radius,
  and optional schedule.
- `StopMonitor` registers each enabled stop as a `CLMonitor` circular geofence.
  iOS wakes the app when you enter one, even if the app is closed.
- On entry, the stop's schedule is checked, then a ride starts (`RideTracker`):
  a "coming up" notification, live distance while the stop gets closer, and a
  repeating "get off now" alert until you tap "Got it", pass the stop, or about
  three minutes go by. Location is only tracked during a ride.
- `ArrivalDecider` holds the rules for when to alert. It is plain logic with
  unit tests in `ArrivatoTests/`.
- "Try the alert" on the main screen (also "Test alert" on a stop) plays the
  two steps on a timer with the real notifications and tone, no travel needed.
  It also checks that notifications, sound, Time Sensitive and location are set
  so the alert can get through. Its timing lives in `AlertDemo`.

## Known limits

- iOS allows 20 geofences per app, so at most 20 stops are active at once.
- Geofences are not instant and can be late by a minute or more. Choose a
  generous alert distance, especially on fast trains.
- Underground metro has little or no GPS. Alerts there depend on Wi-Fi and cell
  signal and may be late or missed.

## Development

- `main` is always releasable and protected. Work happens on short-lived
  `feat/…`, `fix/…`, `chore/…` and `docs/…` branches and reaches `main` through
  a pull request, merged as one signed, squashed commit.
- Every pull request that changes code is built and tested (unit, integration
  and UI tests) on GitHub Actions (`.github/workflows/ci.yml`); every pull request is scanned for
  secrets.
- Releases are tags named `vX.Y.Z` with a generated changelog (`CHANGELOG.md`,
  from the first release on); [docs/releasing.md](docs/releasing.md) describes
  how one is made.

- `mise run setup` installs the pinned tools and the git hooks; `mise tasks`
  lists the tasks (`build`, `test`, `test:ui`, `lint`, `lint:docs`, `format`,
  `secrets`, `ci`).

See [CONTRIBUTING.md](CONTRIBUTING.md) for the details and
[SECURITY.md](SECURITY.md) for reporting security problems.
[docs/README.md](docs/README.md) lists all the documentation: why the app
works the way it does ([docs/decisions/](docs/decisions/README.md)), tool
choices ([docs/engineering.md](docs/engineering.md)), repository settings
([docs/repository-settings.md](docs/repository-settings.md)) and planned
features ([docs/feature-study.md](docs/feature-study.md)).

## License

[Mozilla Public License 2.0](LICENSE). You may use and share the code, also in
other apps. Changes to Arrivato's own files must stay open under the same
license.
