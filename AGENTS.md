# Santago Agent Harness

This file is the working harness for Codex or other coding agents editing this
repository. Use it as the first project-specific context before changing code.

## Project Snapshot

Santago is a SwiftUI iOS app that reads PhotoKit date/location metadata, groups
hiking photos into mountain albums, and displays those albums on Naver Maps.
The app uses SwiftData for local persistence and keeps photo analysis on device.

Core technologies:

- SwiftUI, PhotoKit, SwiftData
- Naver Maps SDK (`NMapsMap`)
- Firebase Core / Analytics / Crashlytics
- UserNotifications
- Core ML model resource for summit-marker analysis

## Repository Shape

Trackable app surface:

- `Santago/`: app source, assets, privacy manifest, bundled JSON resources
- `Santago.xcodeproj/`: Xcode project and package references
- `SantagoTests/`: unit tests and test resources
- `README.md`: public project overview
- `.gitignore`: local build output and secret config exclusions

Local-only working material:

- `SantagoResources/`: research notes, map screenshots, boundary extraction
  artifacts, helper scripts, and local tooling. This directory is intentionally
  ignored by git and is not required for iOS app compilation.
- `Build/` or `DerivedData/`: disposable build outputs and caches.

Private local config:

- `GoogleService-Info.plist` is referenced by the app target and required for
  Firebase-enabled builds, but must not be committed.
- `Maps.xcconfig` is referenced as the project build configuration and must
  define the Naver Maps client ID, but must not be committed.

Do not move or delete the two private config files just because they are
ignored; the Xcode project expects them at the repository root.

## Important Paths

- App entry: `Santago/App/SantagoApp.swift`
- Firebase/Naver setup: `Santago/App/SantagoNotificationDelegate.swift`
- App shell: `Santago/Presentation/App/Views/AppRootView.swift`
- Album dashboard: `Santago/Presentation/Album/Views/AlbumDashboardView.swift`
- Album view model: `Santago/Presentation/Album/ViewModels/AlbumDashboardViewModel.swift`
- Photo loading: `Santago/Data/Photo/PhotoLibraryService.swift`
- Matching/grouping data flow: `Santago/Data/Album/AlbumUseCases.swift`
- Mountain data: `Santago/Data/Mountain/MountainData.swift`
- National park boundaries: `Santago/Data/Mountain/NationalParkBoundaryData.swift`
- Persistent records: `Santago/Data/Persistence/SwiftDataHikeRecordRepository.swift`
- Bundled mountain data: `Santago/Resources/mountains.json`
- Mountain boundaries: `Santago/Resources/mountain_boundaries.json`
- National park boundaries: `Santago/Resources/national_park_boundaries.json`
- Course data: `Santago/Resources/mountain_courses.json`
- Experimental scoring code: `Santago/Presentation/Experiment/`

## Architecture Template

Follow the existing layering unless a task clearly requires otherwise:

- `App`: dependency wiring, app lifecycle, SDK initialization, root navigation
- `Domain`: entities, repository protocols, app-facing use case interfaces
- `Data`: PhotoKit, SwiftData, mountain resource loaders, album generation,
  export, background/notification services
- `Presentation`: SwiftUI views, view models, Naver map bridges, debug/lab UI
- `DesignSystem`: shared theme colors, card styling, and button styles

Prefer adding behavior to the closest existing layer over creating a new cross
cutting abstraction. For example, album-generation changes usually belong near
`Data/Album` and album UI changes near `Presentation/Album`.

## Design System Notes

`Santago/DesignSystem/SantagoTheme.swift` is the current source of truth.

- Visual tone: warm outdoor album, using cream, sage, deep green, sky, peach,
  soft white, muted text, and light meadow/mist accents.
- Cards: `santagoCard` uses a soft card gradient, continuous rounded rectangle,
  thin white stroke, and gentle shadow.
- Primary actions: deep-green gradient buttons with 18px continuous corners.
- Secondary actions: soft-white surface, deep-green text, subtle sage border.
- Avoid introducing a competing palette or one-off component style unless the
  feature scope justifies extending the design system.

## Current Product Rules

- The primary album extraction flow should use boundary-based matching.
- National-park mountains should resolve to national-park boundary recognition.
- Non-national-park mountains should resolve to mountain-specific boundaries.
- Radius fallback is only a safety net for non-national-park mountains that lack
  explicit boundary data.
- The score-based hike-candidate logic is intentionally parked under
  `Santago/Presentation/Experiment/`. Do not reconnect it unless explicitly
  asked.
- Debug-only boundary tooling or lab views should stay behind `DEBUG` checks.

## Editing Rules

- Prefer small, targeted changes that match the existing SwiftUI and service
  patterns.
- Inspect the current files before relying on older conversation context.
- Do not revert unrelated user changes.
- Do not commit or print secret values from `Maps.xcconfig` or
  `GoogleService-Info.plist`.
- Keep local research/output files under `SantagoResources/` unless the user
  explicitly wants them promoted into the app bundle.
- Avoid adding app-facing claims about third-party lists, public data, or Naver
  unless the source/licensing implication has been checked.

## Verification

Default build verification:

```sh
xcodebuild \
  -project Santago.xcodeproj \
  -scheme Santago \
  -destination 'generic/platform=iOS Simulator' \
  build-for-testing
```

Use simulator launch/UI validation only when the user asks for it. If a request
explicitly says not to run the simulator, build only.

Useful lightweight checks:

```sh
git check-ignore -v GoogleService-Info.plist Maps.xcconfig SantagoResources
rg -n "mountain_boundaries|national_park_boundaries|HikeCandidateExperiment" Santago
```

## Boundary Data Workflow

The committed app consumes only JSON resources under `Santago/Resources/`.
Research screenshots, GeoJSON, overlays, previews, and generated candidates
belong under `SantagoResources/`.

When changing boundary data:

1. Update the relevant resource JSON in `Santago/Resources/`.
2. Verify that the mountain or national park name/id matches the loader model.
3. Check point counts and bounds after editing large polygons.
4. Build with `build-for-testing`.
5. Do not remove fallback or safety behavior without first auditing resource
   coverage.

## Git Hygiene

Before an initial public push, expect the intended tracked set to be the app,
tests, Xcode project, README, gitignore, and this harness file. The following
should remain ignored unless the user says otherwise:

- `SantagoResources/`
- `Build/`
- `DerivedData/`
- `GoogleService-Info.plist`
- `Maps.xcconfig`
- `.DS_Store`

If git status is unavailable or the folder is not initialized yet, use direct
file inspection and build commands for verification.
