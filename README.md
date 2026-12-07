# TrainingTracker

Трекер силовых тренировок с автопрогрессией весов, таймером отдыха и графиками прогресса. В репозитории две версии:

- **iOS + WidgetKit + watchOS** (`ios/TrainingTracker/`) — нативное приложение на SwiftUI с Live Activity таймером, виджетами экрана Домой и компаньоном для Apple Watch.
- **Web PWA** (корень репозитория) — лёгкая веб-версия без зависимостей, работает в браузере и добавляется на экран Домой iPhone.

## Запуск iOS-приложения

Требования: Mac с Xcode 15+, iPhone с iOS 17+ (опционально Apple Watch).

1. Открой `ios/TrainingTracker/TrainingTracker.xcodeproj` в Xcode.
2. В настройках проекта выбери каждый таргет (`TrainingTracker`, `TrainingTrackerWidget`, `TrainingTrackerWatch`) → **Signing & Capabilities**:
   - Укажи свой **Team** (подойдёт бесплатный Apple ID).
   - Поменяй **Bundle Identifier** на свой уникальный (например, `com.yourname.TrainingTracker`, `com.yourname.TrainingTracker.Widget`, `com.yourname.TrainingTracker.watchkitapp`).
   - Обнови `WKCompanionAppBundleIdentifier` в `ios/TrainingTracker/TrainingTrackerWatch/Info.plist`, чтобы он совпадал с Bundle Identifier основного приложения.
   - Если используешь App Groups на платном аккаунте, обнови идентификатор группы в `*.entitlements` и в `WorkoutStore.appGroupID` (`ios/TrainingTracker/Shared/WorkoutModels.swift`). На бесплатном Apple ID можно удалить capability **App Groups** у таргетов (приложение автоматически сохранит данные в локальный `UserDefaults`).
3. Подключи iPhone по кабелю, выбери схему `TrainingTracker` и нажми `Cmd + R`.
4. На iPhone при первом запуске открой **Настройки → Основные → VPN и управление устройством** и доверь сертификат разработчика.

## Запуск Web PWA

Любой статический HTTP-сервер из корня репозитория:

```bash
python3 -m http.server 8080
```

Открой `http://localhost:8080` в браузере (или по локальному IP с телефона и добавь на экран «Домой» через Safari → Поделиться → На экран «Домой»). Все данные хранятся локально в `localStorage`.
