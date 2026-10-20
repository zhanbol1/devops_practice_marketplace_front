# UCA Marketplace (Flutter)

[![Frontend CI/CD](https://github.com/zhanbol1/devops_practice_marketplace_front/actions/workflows/ci-cd.yml/badge.svg?branch=test)](https://github.com/zhanbol1/devops_practice_marketplace_front/actions/workflows/ci-cd.yml)

Flutter marketplace for web, Android, and iOS, backed by the sibling
[FastAPI service](../devops_practice_marketplace_back/README.md). UCA users sign
in with emailed one-time codes; authenticated requests use JWTs. Images are
stored in SeaweedFS and served through Caddy, alongside the API and web app.

## Features

- Sign-in for `@ucentralasia.org` accounts with a six-digit email code
- Session persistence through `flutter_secure_storage`
- Listing feed, search, categories, price filters, and sorting
- Listing creation/editing, image uploads, and permanent deletion
- Favorites, editable profiles and avatars, and public seller profiles
- Listing chats with WebSocket messages, image attachments, and read status
- Light and dark themes

Push notifications are not implemented. Messages arrive through an active
WebSocket connection and are loaded from history when opening a chat.

## Requirements

- Flutter with Dart `>=3.12.1 <4.0.0`; CI and the Docker build pin Flutter `3.47.6`
- Chrome for web development, or an Android/iOS device or emulator; iOS builds
  require macOS
- A reachable backend; see the
  [backend deployment guide](../devops_practice_marketplace_back/DEPLOYMENT.md)

Run commands from this frontend directory:

```bash
flutter doctor
flutter devices
flutter pub get --enforce-lockfile
```

## Production web deployment

Keep the repositories beside each other:

```text
marketplace/
  devops_practice_marketplace_back/
  devops_practice_marketplace_front/
```

In the backend directory, copy `.env.example` to `.env` and replace the
placeholders. Configure a public `DOMAIN` hostname without a scheme or path,
DNS, database/storage credentials, JWT/OTP secrets, and Resend credentials with
a verified sender domain. Then run from the backend directory:

```bash
docker compose config --quiet
docker compose up -d --build
```

Compose builds the Flutter web app and serves it with Nginx behind Caddy at
`https://<DOMAIN>`. The API is at `/api/v1`, documentation at `/docs`, and uploaded
images at `/storage`. The one-shot migration service runs before the API starts.
Review the backend guide's migration notes before upgrading an existing database.

The frontend Dockerfile builds web assets using the locked dependencies. Web
builds use the origin that serves the page by default, so the same image can be
used with different deployment hostnames. An `API_BASE_URL` override is compiled
into the app; setting it as a runtime Nginx environment variable has no effect.

Pushes to the `test` branch run formatting, analysis, and tests, publish a GHCR
image, and deploy the frontend to the VPS. Required secrets and deployment steps
are described in the backend deployment guide.

## Development

Use the deployed HTTPS backend for a local client:

```bash
flutter run -d chrome --web-port=8080 --dart-define=API_BASE_URL=https://marketplace.example.com
flutter run -d <device-id> --dart-define=API_BASE_URL=https://marketplace.example.com
```

Replace the example hostname with your backend's actual origin. A browser client
on `http://localhost:8080` needs that origin added to the API's
`CORS_ALLOWED_ORIGINS`. The production Compose file sets CORS to the deployed
HTTPS origin, so local web development requires a Compose environment override
or a separately configured local API.

Defaults in `lib/core/config.dart` when no override is supplied:

| Client | API origin |
|---|---|
| Web | Current page origin (`Uri.base.origin`) |
| Android | `http://10.0.2.2` (emulator host alias) |
| Other native platforms | `http://localhost` |

These native defaults require an API reachable at those addresses. The supplied
Compose stack expects a production HTTPS hostname and does not configure a local
HTTP stack. Setting `DOMAIN=http://localhost` or `DOMAIN=:80` alone is insufficient:
Compose also constructs HTTPS CORS and public storage URLs from `DOMAIN`.

For a separately configured API running on the host at port 8000:

```bash
flutter run -d <android-emulator-id> --dart-define=API_BASE_URL=http://10.0.2.2:8000
flutter run -d <device-id> --dart-define=API_BASE_URL=http://192.168.1.10:8000
```

Set `API_BASE_URL` without a trailing slash or `/api/v1`; the client adds the
prefix and derives the WebSocket URL from the same origin. For physical devices,
use a host address reachable on the device's network. The backend's
`S3_PUBLIC_URL` must also be reachable by the client for uploaded images to load.

For a standalone web build:

```bash
flutter build web --release --no-wasm-dry-run --pwa-strategy=none
```

Serve `build/web` behind the backend proxy, or compile with
`--dart-define=API_BASE_URL=https://<backend-hostname>` and configure API CORS for
the web app's origin. `nginx.conf` supplies SPA routing and asset cache rules.

## Authentication

1. `POST /api/v1/auth/email/request` with `email` returns HTTP 202 and
   `expires_in`, `resend_after`, and `requires_password`.
2. `POST /api/v1/auth/email/verify` with `email` and the six-digit `code` returns
   `access_token`, `token_type`, and `is_new_user`. The first successful sign-in
   creates the profile automatically.
3. REST uses `Authorization: Bearer <token>`; chat WebSockets use `?token=<token>`.

The reserved `uca_marketplace_admin@admin.com` account uses a password in the
same form: the request returns `requires_password: true`, and verification sends
the password in `code`. See the backend README for first-password setup behavior.
The old `/auth/register` and `/auth/login` routes are removed.

Sign-out clears the local token. An authenticated REST 401 returns the user to
sign-in. Refresh tokens and server-side token revocation are not implemented.

## Project layout

| Path | Purpose |
|---|---|
| `lib/main.dart` | Session restoration and app startup |
| `lib/core/` | Configuration, session, API client, routing, and theme |
| `lib/features/` | Authentication, listings, chats, profiles, and uploads |
| `lib/models/` | API data models |
| `test/` | Flutter tests |
| `web/`, `android/`, `ios/` | Web and native project configuration |
| `Dockerfile`, `nginx.conf` | Production web build and serving |
| `design/` | Original HTML design prototype |
| [MOBILE_API.md](MOBILE_API.md) | API and client architecture reference |

## Checks

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```
