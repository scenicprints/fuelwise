# FuelWise

A personal fuel-efficiency tracker **and** trip planner for Android, built with Flutter.

Log a fill-up (odometer + gallons + price) and FuelWise handles the rest — MPG,
cost per mile, spending trends, best-value stations, and trip estimates that run
on *your* real numbers. Data lives in a private GitHub repo (versioned backup +
cross-device sync) with a local cache so it keeps working while you're driving
out of signal.

## Status

Built in phases:

- **Phase 1 — foundation:** multi-vehicle fuel log, dashboard + trends, manual
  trip planner, GitHub data-sync, and CI that builds the APK onto a GitHub Release.
- **Phase 2 — Google Maps key:** live gas prices + fastest-vs-most-efficient routes.
- **Phase 3 — OBD-II dongle (Vgate iCar Pro BLE):** live per-trip fuel, automatic
  city/highway classification, and efficiency-aware route suggestions.

## How it's built

There is no local Android toolchain in the loop — **GitHub Actions builds the
signed APK in the cloud**. Push a `v*` tag and the workflow publishes an
installable APK to a GitHub Release; the app checks that same endpoint for updates.

The repo tracks `lib/`, `pubspec.yaml`, and assets; the `android/` project is
generated during CI (see [.github/workflows/build.yml](.github/workflows/build.yml)).

## Install

Grab the latest `fuelwise.apk` from the [Releases](../../releases) page and open it
on your Android phone (allow "install from this source" when prompted).

## Roost bridge

Every fill-up is also a spending event, and Roost (the money app) keeps a weekly
tally the phone types by hand. `roost_sync.dart` writes the gas charge there so
it is never typed twice: `Store.addFillUp/updateFillUp/deleteFillUp` call into
`RoostSync`, which PATCHes `spend_log/fw_<fillUpId>` in Firestore over REST.

- **The doc id is derived, never random.** A re-send overwrites its own row, an
  edit updates it, a delete removes it. Nothing can duplicate.
- **Only fill-ups logged from here on.** `_sent` holds the ids this app actually
  pushed; editing a fill-up from before the bridge existed does nothing.
- **Failures queue** in SharedPreferences and go out on the next app start. A
  fill-up logged at a pump with no signal must not vanish from the budget.
- Amount is `gallons x pricePerGallon`, category **Fuel**, note is the station
  and gallons, and the row is tagged `source: fuelwise` so Roost's phone screen
  marks where it came from.

Credentials are compiled in from repo secrets **ROOST_EMAIL** and
**ROOST_PASSWORD** (`--dart-define` in the build step). With no secrets set the
build still succeeds, CI prints a warning, and the bridge stays dormant. The
Firebase web API key is not a secret and is in the source; the Firestore rules,
locked to one UID, are what protect the data. Note what that means: an APK built
with those secrets can read and write everything in Roost, not only spend_log.
