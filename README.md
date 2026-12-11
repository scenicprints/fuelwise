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

## Trip mode

One switch on the **Trips** tab wraps a stretch of driving. While it is on,
nothing about normal logging changes — a fill-up still lands in the fuel log, a
drive still lands in the drive log — but each entry is also stamped with the
running trip's id. A trip is therefore a *second view over real entries*, never
a separate copy:

- **Logged twice, stored once.** `Store.addFillUp` / `Store.addDrive` stamp
  `tripId` from `activeTripId`, so there is exactly one place where membership
  is decided and no entry can drift out of sync with the main log.
- **Deleting a trip never deletes data.** `deleteTripLog` (and *Discard* on a
  running trip) clears the stamp and drops the `TripLog`; the fill-ups and
  drives stay exactly where they were.
- **Toggling off ends the trip and shows the stats** — distance, fuel spend,
  trip MPG, time out, city/highway split, time moving vs stopped, average
  speed, average pump price, fuel cost per mile, best leg, and the hybrid's
  battery range. Past trips stay on the Trips tab, tap to reopen the summary.
- **Distance comes from the odometer when it can.** Enter the reading at the
  start and the end and the trip's mileage is exact; otherwise it is added up
  from the OBD-logged drives. The summary says which figure it used.
- **A drive still in progress is banked** into the trip before it closes, and
  a trip in progress shows a chip in the app bar from every tab.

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
