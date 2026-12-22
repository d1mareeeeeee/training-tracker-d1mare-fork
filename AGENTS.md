# AGENTS.md

Guidelines for coding agents working in `training-tracker-d1mare-fork`.

## Repository Overview

Two apps live in this repository:

1. **Native Apple apps (`ios/TrainingTracker/`)** — actively developed on `feature/free-workout-log`:
   - An iOS SwiftUI **free-form workout log** (Russian UI) with a **5-tab floating bar** (`Главная`, `Планы`, `Упражнения`, `Прогресс`, `Настройки`), an exercise library with base comments (`LibraryExercise.note`), muscle group management (add/rename/delete), **static weekly workout plans (Mon–Sun)** applied when creating a new workout on `Главная`, training locations, editable workout date & note, partial reps (`Парт.`), RIR, superset linking (`linkedToPrevious`) edited in a single unified window, long-press drag-and-drop exercise reordering, copy-to-today with per-set `.pending`/`.edited` states, Swift Charts progress tracking (unit-normalized to the latest entry), and JSON backup export/import (v1, including plans & library notes).
   - A **WidgetKit** home-screen widget (`systemSmall`, `systemMedium`) showing the last workout.
   - A **watchOS** target (`TrainingTrackerWatch`) — **deprioritized / out of scope** unless explicitly requested. Keep `Shared/WorkoutModels.swift` compiling for watchOS as a sanity check, and leave `TrainingTrackerWatchApp.swift` untouched otherwise.
   - Legacy fixed 3-split programs, the iPhone rest timer, and Live Activity were intentionally removed in commit `107eb65` (modern weekly plans are user-authored schedules on the `Планы` tab, unrelated to those removed fixed splits).
2. **Web PWA (repository root)** — standalone vanilla HTML/CSS/JS/Service Worker app (`index.html`, `styles.css`, `app.js`, `data.js`, `sw.js`, `manifest.webmanifest`, `icons/`). It is still on the legacy English 3-split program; keep changes isolated unless explicitly asked to synchronize it with iOS.

## Directory & Key File Map

- `ios/TrainingTracker/Shared/WorkoutModels.swift` — data models (`ThemePalette`, `DesignStyle`, `LibraryExercise` with `note`, `WorkoutSet`, `WorkoutEntry`, `WorkoutEntryGroup`, `WorkoutEntryHelpers` with `groups`/`removeEntry`/`moveGroup`/`applyEdits`, `WorkoutSession` with optional `planId`/`planWeekday`, `Weekday`, `WorkoutPlanDay`, `WorkoutPlan`), `WeightUnit` (including `convert(_:from:to:)`), thread-safe `WorkoutDate` helpers (`daysSince` returns `nil` for future dates, `startOfPeriod`, `weekdayIndex`), `Collection` ordering helpers (`.chronological` / `.reverseChronological`), `WorkoutStore` persistence (`hasActiveDraft`, `loadPlans`/`savePlans`/`upsertPlan`/`deletePlan`, `lastUsedPlanId`, case-insensitive `hasLibraryExercise`, `renameLibraryExercise` duplicate guard + note update, `renameMuscleGroup`/`deleteMuscleGroup`, safe 2-decimal `formatWeight`), migrations, and Backup v1 export/import/validation (backwards-compatible `plans` and `library[].note`, `linkedToPrevious` hygiene on merges). Shared by `TrainingTracker`, `TrainingTrackerWidget`, `TrainingTrackerWatch`, and compiled standalone by `Tests/main.swift` on macOS.
- `ios/TrainingTracker/TrainingTrackerApp/`
  - `TrainingTrackerApp.swift` — app entry point, root 5-tab `TabView`, startup migrations, `plans`, `hasDraft` & `libraryVersion` sync (including on `editingSession` dismiss), sheets/dialogs, launch-arg overrides.
  - `TodayView.swift` — home tab, new/continue workout trigger (`hasDraft`), rest indicator ignoring future-dated sessions, past workout list.
  - `PlansView.swift` — static weekly plan list (`PlansView`) and Mon–Sun plan editor (`PlanEditorView`) using plan mode (weights disabled/dimmed/blurred, optional sets/reps/RIR/notes, library base comment prefill) and drag-and-drop group reordering.
  - `FreeSessionView.swift` — active workout & past-workout editor, one-step plan/day picker (`planPickerCard`) for new empty workouts and metadata-only `planAssignmentRow` for existing/non-empty sessions, location/date/note controls, reusable `WorkoutEntryGroupCard`, `EntryReorderDropDelegate`/`EntryReorderResetDropDelegate`, `ExercisePickerSheet`, unified multi-exercise `ExerciseEntryEditor` (single window for linked groups with `↑`/`↓` internal reorder), sanitized/clamped `NumberField`, note-only entry support, pending-copy finish flow.
  - `ExercisesView.swift` — exercise library with base comments (`ExerciseForm` & list/picker display), muscle group management (`MuscleGroupsSheet` with live rename callback), `libraryVersion` sync, duplicate warnings on both create and rename.
  - `ProgressViewScreen.swift` — volume curve (using `WorkoutDate.weekdayIndex`), KPI pills (rest skips future dates), clickable workout history cards showing location/units/partial reps/RIR/notes.
  - `ExerciseProgressCard.swift` — per-exercise Swift Charts view using `WorkoutDate.startOfPeriod`, unit conversion, same-day aggregation, and filtering out unlogged `0 кг` plan sets on weighted exercises.
  - `SettingsView.swift` — design style, palette, and dated JSON backup export/import UI.
  - `LiquidGlassKit.swift` — theming, backdrop, glass card surfaces, simplified `TopHeaderBar`, 5-tab vertical-layout `FloatingGlassTabBar`.
- `ios/TrainingTracker/TrainingTrackerWidget/TrainingTrackerWidget.swift` — WidgetKit extension (`systemSmall`, `systemMedium`) using `WorkoutDate`, `.chronological.last`, tie-broken top set (skipping empty `0×0` plan sets), bodyweight/lb/partial formatting.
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
- `--ui-tab=today|plans|exercises|progress|settings`
- `--ui-palette=iridescent|aurora|sunset|obsidian|monochrome`
- `--ui-style=liquidRefraction|hydroflask|obsidianLens`

## Intentional Product & UX Behavior (Do Not "Fix" as Bugs)

Read this before reviewing or changing the workout/plan flow — these behaviors were explicitly requested by the user:

1. **The `Планы` tab is strictly a static schedule list & editor**:
   - There are intentionally **no** "Start workout" / «Начать» buttons on `PlansView` or `PlanEditorView`. Plans are templates configured once and consumed only from the new-workout screen on `Главная`.
   - In plan mode (`isPlanMode: true`), weight entry and the `кг`/`фнт` unit picker are intentionally **disabled, dimmed, and blurred**, and saved weights are always forced to `0`.
   - Sets, reps, partial reps, RIR, and notes are all **optional** in plans (an exercise may be saved with `sets: []` and an empty note, or with `0` reps).
   - Adding a new exercise to a plan day starts with `sets: []` (no prefilled weight or default 8 reps) and **automatically prefills `entry.note` from `LibraryExercise.note`** (editable per plan day without modifying the library). The editor hides the `"Из справочника: ..."` footer when the note already equals `libraryNote` to avoid duplication.
2. **One-step workout creation from a plan on `Главная`**:
   - Tapping **«Новая тренировка»** opens `FreeSessionView`. When plans exist and the workout is new & empty, `planPickerCard` defaults to the plan used in the most recent workout (`WorkoutStore.lastUsedPlanId`, falling back to the first plan) and highlights/preselects today's weekday (`Weekday.today()`). Today's weekday stays highlighted even while browsing another day.
   - There is intentionally **no** intermediate «Добавить в тренировку» button: choosing a plan + non-empty weekday directly enables the top-right **«Сохранить»** button (always labeled **«Сохранить»**, never «Завершить»).
   - Pressing **«Сохранить»** creates the workout directly from the chosen plan day with `copyState = nil` (so it does **not** trigger the pending-copies confirmation dialog), sets `planId`/`planWeekday`, and copies `day.note` if the session note is empty. Any exercises added manually before saving are merged without overwriting manual entries that share a `key` with the plan day.
   - After saving a new workout, the app **stays on the current tab** (it intentionally does **not** switch to `Прогресс`), so the user can immediately open the newly created workout from `Главная` to enter actual weights/reps, insert exercises, or reorder them.
3. **Non-empty drafts & past workouts show `planAssignmentRow`**:
   - Once a workout already has entries (either a saved past workout or a resumed/copied draft), `planPickerCard` is intentionally replaced by the compact `planAssignmentRow` menu so the user can inspect/change/clear `planId`/`planWeekday` metadata without silently injecting or overwriting exercises.
   - In a fresh draft, changing the plan/weekday updates `session.planId`/`session.planWeekday` (persisted if the user also enters a location/note, while `hasActiveDraft()` still ignores completely empty sessions).
4. **Unified editing of linked (superset) exercises**:
   - Tapping any exercise inside a linked `WorkoutEntryGroup` (`linkedToPrevious == true`) intentionally opens **all** exercises of that group together in one `ExerciseEntryEditor` sheet, rendered as sequential numbered areas (`1`, `2`, …) with `↑`/`↓` buttons to swap order within the group.
   - `WorkoutEntryHelpers.applyEdits(saved:removedKeys:to:)` intentionally runs `removedKeys` **before** `saved` and writes surviving `saved` items into the sorted slots in `saved`'s order — preserving explicit re-linking (e.g., removing `A` from `[X, A, B]` while linking `B` to `X`) and internal superset reordering. Inside the editor, `removeItem(id:)` clears `items[0].linkedToPrevious = false` when the group head is removed.
5. **Long-press drag-and-drop reordering**:
   - Both `FreeSessionView` and `PlanEditorView` reorder `WorkoutEntryGroup` cards via `.onDrag` + `EntryReorderDropDelegate` (with `EntryReorderResetDropDelegate` attached at `NavigationStack` level and resets on select/picker/weekday switch/`onDisappear`).
   - `.contextMenu` is intentionally **disabled** (`allowContextMenu: false`) on cards in both screens so long-press drag works without gesture conflicts. Removing an exercise is done via «Убрать упражнение» inside `ExerciseEntryEditor`.
6. **Table headers, integer reps & unlogged `0 кг` sets**:
   - `SetColumnsHeader` intentionally uses two separate headers: `Повт.` (full reps) and `Парт.` (partial reps). Both are `Int` (`allowsDecimal: false`); decimals (`Double`, up to 2 places, accepting `.` and `,`) are supported for `Вес` (in workouts) and `RIR`.
   - Because newly created plan workouts contain unlogged sets (`weight == 0`, often `reps == 0`), `ExerciseProgressCard` ignores empty `0×0` sets and omits `0 кг` sessions on weighted exercises (while still plotting purely bodyweight exercises), and `TrainingTrackerWidget` filters out `0×0` sets when picking the top set.
   - `WorkoutDate.daysSince` intentionally returns `nil` for future dates so future-dated workouts do not display as `"Тренировка сегодня"` or enter the 7-day rolling count.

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
