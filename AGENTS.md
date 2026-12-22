# AGENTS.md

Guidelines for coding agents working in `training-tracker-d1mare-fork`.

## Repository Overview

Two apps live in this repository:

1. **Native Apple apps (`ios/TrainingTracker/`)** — actively developed on `feature/free-workout-log`:
   - An iOS SwiftUI **free-form workout log** (Russian UI) with an exercise library, muscle group management (add/rename/delete), training locations, editable workout date & note, partial reps, RIR, superset linking (`linkedToPrevious`), copy-to-today with per-set `.pending`/`.edited` states, Swift Charts progress tracking (unit-normalized to the latest entry), and JSON backup export/import.
   - A **WidgetKit** home-screen widget (`systemSmall`, `systemMedium`) showing the last workout.
   - A **watchOS** target (`TrainingTrackerWatch`) — **deprioritized / out of scope** unless explicitly requested. Keep `Shared/WorkoutModels.swift` compiling for watchOS as a sanity check, and leave `TrainingTrackerWatchApp.swift` untouched otherwise.
   - Fixed split programs, the iPhone rest timer, and Live Activity were intentionally removed in commit `107eb65`.
2. **Web PWA (repository root)** — standalone vanilla HTML/CSS/JS/Service Worker app (`index.html`, `styles.css`, `app.js`, `data.js`, `sw.js`, `manifest.webmanifest`, `icons/`). It is still on the legacy English 3-split program; keep changes isolated unless explicitly asked to synchronize it with iOS.

## Directory & Key File Map

- `ios/TrainingTracker/Shared/WorkoutModels.swift` — data models, `WeightUnit` (including `convert(_:from:to:)`), thread-safe `WorkoutDate` helpers, `Collection` ordering helpers (`.chronological` / `.reverseChronological`), `WorkoutStore` persistence (`hasActiveDraft`, `renameLibraryExercise` duplicate guard, `renameMuscleGroup`/`deleteMuscleGroup`, safe 2-decimal `formatWeight`), migrations, and Backup v1 export/import/validation. Shared by `TrainingTracker`, `TrainingTrackerWidget`, `TrainingTrackerWatch`, and compiled standalone by `Tests/main.swift` on macOS.
- `ios/TrainingTracker/TrainingTrackerApp/`
  - `TrainingTrackerApp.swift` — app entry point, root `TabView`, startup migrations, `hasDraft` & `libraryVersion` sync, sheets/dialogs, launch-arg overrides.
  - `TodayView.swift` — home tab, new/continue workout trigger (`hasDraft`), past workout list.
  - `FreeSessionView.swift` — active workout & past-workout editor, location/date/note controls, exercise picker, sanitized/clamped set editor (`NumberField`), note-only entry support, pending-copy finish flow.
  - `ExercisesView.swift` — exercise library & muscle group management (`MuscleGroupsSheet`), `libraryVersion` sync, duplicate rename warning.
  - `ProgressViewScreen.swift` — volume curve, KPI pills, clickable workout history cards showing location/units/partial reps/RIR/notes.
  - `ExerciseProgressCard.swift` — per-exercise Swift Charts view with unit conversion and same-day aggregation.
  - `SettingsView.swift` — design style, palette, and dated JSON backup export/import UI.
  - `LiquidGlassKit.swift` — theming, backdrop, glass card surfaces, simplified `TopHeaderBar`, floating tab bar.
- `ios/TrainingTracker/TrainingTrackerWidget/TrainingTrackerWidget.swift` — WidgetKit extension (`systemSmall`, `systemMedium`) using `WorkoutDate`, `.chronological.last`, tie-broken top set, bodyweight/lb/partial formatting.
- `ios/TrainingTracker/TrainingTrackerWatch/TrainingTrackerWatchApp.swift` — watchOS rest timer (out of scope for active work).
- `ios/TrainingTracker/Tests/main.swift` — standalone Swift test script for backup/store/date/formatting/migration behavior (not an XCTest target in `.xcodeproj`).
- `ios/TrainingTracker/TrainingTracker.xcodeproj/project.pbxproj` — checked-in Xcode project.
- Repository root — Web PWA files (`index.html`, `styles.css`, `app.js`, `data.js`, `sw.js`, `manifest.webmanifest`, `icons/apple-touch-icon.png`, `icons/icon-192.svg`, `icons/icon-512.svg`).

## Build, Run & Test Commands

Model, date, formatting, migration & backup unit tests:

```bash
cd ios/TrainingTracker && swiftc Shared/WorkoutModels.swift Tests/main.swift -o /tmp/workout-tests && /tmp/workout-tests && rm -f /tmp/workout-tests
```

iOS + Widget simulator build (unsigned):

```bash
xcodebuild -project ios/TrainingTracker/TrainingTracker.xcodeproj -target TrainingTracker -sdk iphonesimulator -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

watchOS simulator build sanity check (unsigned):

```bash
xcodebuild -project ios/TrainingTracker/TrainingTracker.xcodeproj -target TrainingTrackerWatch -sdk watchsimulator -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

Web PWA syntax & logic checks:

```bash
node --check data.js && node --check app.js && node --check sw.js
```

Web PWA local server:

```bash
python3 -m http.server 8080
```

Useful iOS launch arguments for visual inspection:
- `--ui-tab=today|exercises|progress|settings`
- `--ui-palette=iridescent|aurora|sunset|obsidian`
- `--ui-style=liquidRefraction|hydroflask|obsidianLens`

## Conventions & Guardrails

- **Zero external dependencies**: do not add SPM packages, CocoaPods, or npm dependencies unless explicitly requested.
- **UI language**: Russian for iOS, WidgetKit, and watchOS (`WeightUnit.kg = "кг"`, `WeightUnit.lb = "фнт"`); English for the legacy Web PWA.
- **Platform targets & availability**: minimum deployment targets are **iOS 17.0** and **watchOS 10.0**. Always guard iOS 18+ APIs (e.g., `onScrollGeometryChange`) and iOS 26+ APIs (e.g., `.glassEffect`, `GlassEffectContainer`) with `#available(...)` fallbacks.
- **Cross-target safety for `Shared/WorkoutModels.swift`**: it must compile across iOS, watchOS, WidgetKit, and macOS CLI (`swiftc`). Never import `UIKit`, `WidgetKit`, or `WatchKit` there. Keep `loadRestSeconds()` intact while `TrainingTrackerWatch` references it.
- **Dates, sorting & weight formatting**:
  - Always use `WorkoutDate` (`Calendar(identifier: .gregorian)`) for `"yyyy-MM-dd"` parsing/formatting and Russian display labels — do not instantiate ad-hoc `DateFormatter`s without `en_US_POSIX`/gregorian calendar.
  - Always use `.chronological` / `.reverseChronological` on collections of `WorkoutSession` so same-day workouts stay deterministically ordered across views, widget, and prefill logic.
  - Use `WorkoutStore.formatWeight(_:)` (safe against `NaN`/`Infinity`/overflow, supports up to 2 decimal places) and `WeightUnit.convert(_:from:to:)` for cross-unit math.
- **Xcode project updates**: when adding or removing Swift files, update `ios/TrainingTracker/TrainingTracker.xcodeproj/project.pbxproj` (file reference, group membership, and target Sources build phase).
- **Persistence, backups & widget sync**:
  - `WorkoutStore` stores JSON and primitives in `UserDefaults(suiteName: WorkoutStore.appGroupID) ?? .standard` (removing App Groups breaks WidgetKit data sharing).
  - Keep `Codable` models backwards-compatible (use `decodeIfPresent` for new fields).
  - Always call `validate(incoming)` before `merging(incoming)` in `importBackup`, prevent duplicate `entry.key` collisions in merges/migrations, preserve the Backup v1 schema, and update `ios/TrainingTracker/Tests/main.swift` whenever models or backup logic change.
  - Propagate cross-tab changes with `hasDraft`, `libraryVersion`, and `WidgetCenter.shared.reloadAllTimelines()` after mutations that affect widget display.
- **Web PWA Service Worker & safety**:
  - Bump `CACHE_NAME` in `sw.js` (currently `'trainingtracker-v2'`) whenever cached static assets change, and keep dynamic caching restricted to same-origin requests.
  - Never insert user/session strings via `.innerHTML`; use `document.createElement` + `textContent`.
- **Privacy & Git hygiene**: never read, modify, or commit `/private-workouts/`, `/ios/TrainingTracker/TrainingTrackerApp/HistoryImport.swift`, `*.workouts.json`, `*.xcappdata/`, personal signing `DEVELOPMENT_TEAM` values, or `build/` directories.
