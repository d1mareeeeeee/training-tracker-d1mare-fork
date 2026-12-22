# TrainingTracker

Трекер силовых тренировок без внешних зависимостей. В репозитории две версии:

- **iOS + WidgetKit + watchOS** (`ios/TrainingTracker/`) — нативное приложение на SwiftUI: свободный журнал тренировок (русский интерфейс), библиотека упражнений, группы мышц (включая переименование и удаление), места тренировок, полуповторения, RIR, совместные упражнения (суперсеты), копирование тренировки на сегодня с пометками подходов, редактирование даты и заметок, графики прогресса (Swift Charts), экспорт/импорт резервных копий в JSON и виджет экрана «Домой».
  - Фиксированные сплит-программы, таймер отдыха на iPhone и Live Activity были намеренно удалены в коммите `107eb65`.
  - Таргет `TrainingTrackerWatch` (автономный таймер отдыха) остаётся в проекте, но не развивается в приоритете.
- **Web PWA** (корень репозитория) — лёгкая автономная веб-версия (HTML/CSS/JS + Service Worker) на английском языке с классическим 3-сплитовым планом, автоподсказкой весов, таймером отдыха, графиком прогресса и хранением в `localStorage`.

## Запуск iOS-приложения

Требования: Mac с Xcode 15+, iPhone с iOS 17+.

1. Открой `ios/TrainingTracker/TrainingTracker.xcodeproj` в Xcode.
2. В настройках каждого нужного таргета (`TrainingTracker`, `TrainingTrackerWidget`) → **Signing & Capabilities**:
   - Укажи свой **Team**.
   - Поменяй **Bundle Identifier** на свой уникальный (например, `com.yourname.TrainingTracker`, `com.yourname.TrainingTracker.Widget`).
   - Если используешь **App Groups**, обнови идентификатор группы в `*.entitlements` и в `WorkoutStore.appGroupID` (`ios/TrainingTracker/Shared/WorkoutModels.swift`).
   - **Важно про бесплатный Apple ID**: если удалить capability **App Groups**, основное приложение продолжит работать через локальный `UserDefaults.standard`, но **виджет экрана «Домой» перестанет видеть тренировки**, так как у расширения свой изолированный контейнер данных.
3. Подключи iPhone, выбери схему `TrainingTracker` и нажми `Cmd + R`.
4. На iPhone при первом запуске открой **Настройки → Основные → VPN и управление устройством** и доверь сертификат разработчика.

## Тесты и проверка сборки

Юнит-тесты моделей, дат, форматирования, миграций и резервного копирования (JSON v1):

```bash
cd ios/TrainingTracker && swiftc Shared/WorkoutModels.swift Tests/main.swift -o /tmp/workout-tests && /tmp/workout-tests && rm -f /tmp/workout-tests
```

Сборка iOS-приложения и виджета под симулятор (без подписи):

```bash
xcodebuild -project ios/TrainingTracker/TrainingTracker.xcodeproj -target TrainingTracker -sdk iphonesimulator -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

## Запуск Web PWA

Любой статический HTTP-сервер из корня репозитория:

```bash
python3 -m http.server 8080
```

Открой `http://localhost:8080` в браузере (или по локальному IP с телефона и добавь на экран «Домой» через Safari → Поделиться → На экран «Домой»). Все данные хранятся локально в `localStorage`.
