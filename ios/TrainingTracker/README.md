# TrainingTracker iOS + WidgetKit Setup

1. Установи **Xcode** из Mac App Store.
2. Создай новый проект: `File → New → Project → iOS App` (Interface: SwiftUI, Language: Swift, Name: `TrainingTracker`).
3. Добавь виджет: `File → New → Target → Widget Extension` (Name: `TrainingTrackerWidget`, без Live Activity).
4. В настройках **Signing & Capabilities** для обоих таргетов (`TrainingTracker` и `TrainingTrackerWidget`) добавь **App Groups** → `group.com.misha.trainingtracker`.
5. Замени сгенерированные файлы на готовые из этой папки:
   - `Shared/WorkoutModels.swift` (добавь в Target Membership для обоих таргетов)
   - `TrainingTrackerApp/TrainingTrackerApp.swift` (в таргет приложения)
   - `TrainingTrackerWidget/TrainingTrackerWidget.swift` (в таргет виджета)
6. Подключи iPhone по кабелю и нажми `Cmd + R`. После этого виджет появится в списке виджетов экрана Домой.
