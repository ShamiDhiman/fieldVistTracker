# FieldVisitTracker

FieldVisitTracker is a small offline-first iOS app for recording shop visits and synchronizing them when a connection is available. It is built as a focused native take-home assignment with no third-party dependencies.

## Features

- Today’s visit list with outcome, note, timestamp, and sync status.
- Add Visit form with required shop name/outcome and optional note validation.
- Local SwiftData persistence across app termination and relaunch.
- Pending, Synced, and Failed states (with an internal Uploading state shown as Pending).
- Sequential, idempotent synchronization using each visit’s stable UUID.
- Automatic retry with capped exponential backoff after transient errors.
- Automatic sync when connectivity returns or the app becomes active.
- Manual retry for failed visits.
- Recovery of uploads interrupted by app termination.
- A deterministic local mock API plus a URLSession-based API implementation ready for a real endpoint.

## Technology stack

- Swift and SwiftUI
- SwiftData (iOS 17+)
- URLSession
- Network framework (`NWPathMonitor`)
- XCTest and XCUITest

## Open and run

1. Open `FieldVisitTracker.xcodeproj` in Xcode 27.2.
2. Select the `FieldVisitTracker` scheme.
3. Choose an iOS 17-or-later simulator or device.
4. Press Run.

The project was built and tested with Xcode 27.2 and an iOS 17.0.1 simulator. Older Xcode versions have not been verified.

The app uses the success-mode local mock API by default. Visit data remains local first; it only uploads after `NWPathMonitor` reports an available connection.

### Simulate upload failures in Debug

For deterministic development testing, add one of these launch arguments to the app scheme’s **Arguments Passed On Launch** section:

- `-mockAPIBehavior failOnce` — the first upload for each visit fails, then a retry succeeds.
- `-mockAPIBehavior alwaysFail` — every upload fails and remains stored locally as Failed.

These options are compiled only in Debug builds; normal app behavior remains success-mode mock synchronization.

## Run tests

In Xcode, choose **Product > Test**. From Terminal:

```sh
xcodebuild -project FieldVisitTracker.xcodeproj \
  -scheme FieldVisitTracker \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0.1' \
  test
```

The unit suite covers persistence, relaunch persistence, offline/reconnect synchronization, failure/retry behavior, duplicate prevention, and interrupted-upload recovery.

## Architecture

The app follows a small MVVM split:

- `Models/Visit.swift`: SwiftData record, outcome/status types, and upload payload.
- `Views/`: SwiftUI list, add form, and visit-row presentation.
- `ViewModels/`: form state and validated local persistence.
- `Services/`: network reachability, sync orchestration, URLSession transport, and local mock transport.

`Visit` is saved to SwiftData before any upload is attempted. `SyncManager` uploads eligible records serially and stores the transition to Uploading before issuing a request. The visit UUID is used as the idempotency key; together with the manager’s single in-flight sync guard, this prevents duplicate uploads. On the next launch, any interrupted Uploading record is returned to Pending.

## Known limitations

- The shipped app intentionally uses a local mock service; no external backend is configured.
- Background execution is opportunistic. Retries occur when the app is active, foregrounded, manually retried, or observes connectivity returning; there is no `BGTaskScheduler` integration.
- The UI groups visits by the device’s current calendar day and does not expose historical-date filtering.

## Future improvement

Add a background processing task with server-side idempotency support so pending visits can synchronize even when the app is not foregrounded.
