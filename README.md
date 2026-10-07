# Marketplace (mobile)

[![Frontend CI/CD](https://github.com/zhanbol1/devops_practice_marketplace_front/actions/workflows/ci-cd.yml/badge.svg?branch=test)](https://github.com/zhanbol1/devops_practice_marketplace_front/actions/workflows/ci-cd.yml)

Flutter-приложение маркетплейса для Android и iOS. Работает с
[собственным FastAPI-бэкендом](../devops_practice_marketplace_back/README.md):
вход по e-mail и паролю, JWT-аутентификация, REST API и WebSocket-чаты.
Изображения хранятся в SeaweedFS и доступны через Caddy.

## Возможности

- Регистрация по e-mail, паролю и имени; вход по e-mail и паролю.
- Сохранение JWT в защищённом хранилище устройства, восстановление сессии при запуске.
- Лента, поиск, категории, фильтры по цене и сортировка.
- Создание, редактирование и удаление своих объявлений, загрузка фотографий.
- Избранное, свой профиль и публичные профили продавцов.
- Чаты по объявлениям через WebSocket, светлая и тёмная темы.

## Требования

- Flutter SDK с Dart `>=3.12.1 <4.0.0`.
- Android-устройство/эмулятор или iOS-устройство/симулятор (сборка iOS — на macOS).
- Запущенный FastAPI-бэкенд с PostgreSQL, SeaweedFS и Caddy.

```bash
flutter doctor
flutter devices
flutter pub get
```

## Запуск бэкенда

В папке `devops_practice_marketplace_back` настройте `.env` по `.env.example`, затем:

```bash
docker compose up -d --build
docker compose exec web alembic -c /workspace/alembic.ini upgrade head
```

Для локального запуска используйте `DOMAIN=http://localhost` в `.env`, как в шаблоне.
Если раньше был указан `DOMAIN=localhost`, обновите значение и повторите
`docker compose up -d`: без `http://` Caddy перенаправляет запросы на HTTPS.

Caddy предоставляет API на порту 80. Документация доступна по адресу
`http://localhost/docs`. Подробности — в README бэкенда.

## Запуск приложения

По умолчанию `lib/core/config.dart` использует Caddy:

| Устройство | Адрес бэкенда |
|---|---|
| Android-эмулятор | `http://10.0.2.2` |
| iOS-симулятор | `http://localhost` |

```bash
flutter run
flutter run -d <device-id>
```

Для Android-эмулятора или физического устройства установите `DOMAIN=:80`
в `.env` бэкенда и повторите `docker compose up -d`: этот адрес принимает
запросы с любым локальным именем хоста. Для физического устройства задайте
в `API_BASE_URL` адрес компьютера в локальной сети.
При запуске FastAPI напрямую укажите порт 8000:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
flutter run --dart-define=API_BASE_URL=https://marketplace.example.com
```

`API_BASE_URL` задаётся без завершающего `/` и без `/api/v1`. Приложение добавляет
префикс самостоятельно и использует тот же хост для WebSocket-чата.
Для просмотра загруженных изображений на устройстве задайте в `.env` бэкенда
`S3_PUBLIC_URL=http://<доступный-устройству-хост>/storage` и перезапустите backend.

Нативные проекты настроены для Android и iOS. `web/` — заготовка Flutter;
Фотографии объявлений и аватары отображаются и загружаются из байтов, без доступа
к файловой системе устройства.
Push-уведомления сейчас не реализованы; сообщения приходят через активный WebSocket
и загружаются из истории при открытии чата.

## Аутентификация

- `POST /api/v1/auth/register`: `email`, `password` (8–128 символов), `full_name` (2–255 символов).
- `POST /api/v1/auth/login`: `email`, `password`.
- Ответ содержит `access_token`, который клиент хранит через `flutter_secure_storage`.
- REST-запросы передают `Authorization: Bearer <token>`, WebSocket — `?token=<token>`.
- Выход удаляет локальный токен; ответ 401 на авторизованный REST-запрос возвращает на экран входа.
- Обновление токенов не реализовано: после истечения сессии нужно войти повторно.

## Структура проекта

| Путь | Назначение |
|---|---|
| `lib/main.dart` | Восстановление сессии и запуск приложения |
| `lib/core/` | Конфигурация, сессия, API-клиент, роутинг и тема |
| `lib/features/` | Авторизация, объявления, чаты, профили и загрузки |
| `lib/models/` | Модели данных API |
| `test/` | Тесты Flutter |
| `android/`, `ios/` | Нативные проекты |
| `design/` | HTML-прототип и описание исходного дизайна |
| [MOBILE_API.md](MOBILE_API.md) | Контракт API и взаимодействие с бэкендом |

## Проверка изменений

```bash
flutter analyze
flutter test
```

При проблемах со сборочным кэшем выполните `flutter clean`, затем `flutter pub get`.
