# TrainingTracker (`ios/TrainingTracker/`)

Готовый Xcode-проект для нативных Apple-таргетов:

- `TrainingTracker` — iOS-приложение (SwiftUI, iOS 17.0+, русский интерфейс): свободный журнал тренировок, библиотека упражнений, группы мышц, места, графики прогресса и JSON-бэкапы.
- `TrainingTrackerWidget` — виджет экрана «Домой» (`systemSmall`, `systemMedium`), показывающий последнюю тренировку.
- `TrainingTrackerWatch` — watchOS-таргет с автономным таймером отдыха (watchOS 10.0+; не является текущим приоритетом, но сохраняет совместимость с `Shared/WorkoutModels.swift`).

## Структура

- `Shared/WorkoutModels.swift` — общие модели, `WorkoutDate`, `WeightUnit`, `WorkoutStore`, миграции и Backup v1 (подключён ко всем таргетам и к CLI-тестам).
- `TrainingTrackerApp/` — экраны и UI-компоненты iOS-приложения.
- `TrainingTrackerWidget/` — код, `Info.plist` и entitlements виджета.
- `TrainingTrackerWatch/` — код, `Info.plist` и entitlements watchOS-приложения.
- `Tests/main.swift` — автономный Swift-скрипт для проверки моделей, дат, миграций и резервного копирования.

## Настройка и проверка

Подробная инструкция по подписи, App Groups (и предупреждение о работе виджета на бесплатном Apple ID), а также команды запуска тестов и сборки находятся в корневом [README.md](../../README.md).
