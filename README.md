# marketplace (mobile)

Flutter-приложение маркетплейса. Использует Firebase (Auth, Cloud Functions,
Messaging) и FastAPI-бэкенд ([marketplace-Backend](../marketplace-Backend)).

## Требования

- Flutter SDK (канал совпадает с `environment.sdk: ^3.12.1` в `pubspec.yaml`)
- Подключённое устройство/эмулятор Android, симулятор iOS (только на macOS) или Chrome для web
- `flutter doctor` без критичных ошибок

Проверить, что видит Flutter:

```bash
flutter doctor
flutter devices
```

## Установка зависимостей

```bash
flutter pub get
```

## Запуск

По умолчанию приложение стучится на бэкенд по адресу из
`lib/core/config.dart`:

- Android-эмулятор → `http://10.0.2.2:8000` (алиас localhost хост-машины)
- iOS-симулятор / web / desktop → `http://localhost:8000`

### Вариант A — против локального бэкенда

Убедитесь, что backend запущен локально (см. README в
`marketplace-Backend`, обычно `docker-compose up` или `uv run uvicorn app.main:app --reload`),
затем просто:

```bash
flutter run
```

### Вариант B — против задеплоенного бэкенда (Cloud Run)

Бэкенд задеплоен на Cloud Run:
`https://marketplace-backend-exfdfzcmaa-uc.a.run.app`

Передайте URL через `--dart-define`, чтобы не трогать код:

```bash
flutter run --dart-define=API_BASE_URL=https://marketplace-backend-exfdfzcmaa-uc.a.run.app
```

### Выбор конкретного устройства

```bash
flutter devices                 # посмотреть список
flutter run -d <device-id>      # запустить на конкретном
flutter run -d chrome           # запустить в браузере
```

## Полезные команды

```bash
flutter analyze     # статический анализ
flutter test        # тесты
flutter clean       # очистить сборочный кэш при странных ошибках сборки
```

## Смена бэкенда для Cloud Functions (OTP по e-mail)

Если нужно указать другой URL для Cloud Functions (`send_email_otp`,
`verify_email_otp`), используйте:

```bash
flutter run --dart-define=CLOUD_FUNCTIONS_BASE_URL=https://<region>-<project>.cloudfunctions.net
```

Локальный эмулятор функций включается флагом:

```bash
flutter run --dart-define=USE_FUNCTIONS_EMULATOR=true
```
