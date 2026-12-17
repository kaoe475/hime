# HiMe — приложение

Flutter-клиент HiMe (Android). Документация проекта — в родительской папке, начните с `00 Старт/HiMe.md`.

Приложение бесплатное; платных сервисов HiMe нет, ИИ — только по своему API-ключу.

## Скачать

APK: [GitHub Releases](https://github.com/kaoe475/hime/releases/latest) (Android 10+, `dev.hime.app`).

## Запуск

```bash
flutter pub get
dart run build_runner build
flutter run
```

Проверки:

```bash
flutter analyze
flutter test
flutter build apk --debug
```

## Release-сборка

Нужен `android/key.properties` с путём к keystore и паролями (в git не коммитится; подробности — `07 План/Релиз и установка.md` в документации):

```properties
storePassword=...
keyPassword=...
keyAlias=hime
storeFile=/path/to/hime-release.jks
```

```bash
flutter build apk --release --split-per-abi
flutter build apk --release
```

Без `key.properties` release подписывается debug-ключом. Артефакты: `build/app/outputs/flutter-apk/app-*-release.apk`.

## Структура

- `lib/core` — модели, Drift, репозитории, уведомления, строки.
- `lib/features` — экраны по фичам.
- `lib/app` — провайдеры, роутер, тема.
- `test` — юнит-тесты.

Требования: Flutter 3.50+, JDK 17, Android SDK 37 (`minSdk 29`, `targetSdk 36`).
