# Mobile API & Architecture Guide

Reference for the Flutter client. The self-hosted FastAPI backend provides authentication,
REST endpoints, and WebSocket chat under `/api/v1`. Images are stored in SeaweedFS through
its S3-compatible API and served through Caddy.

## 1. Base URLs

| Environment | Base URL |
|---|---|
| Production Docker Compose via Caddy | `https://<DOMAIN>` |
| Android emulator to a separately configured local API | `http://10.0.2.2:8000` |
| FastAPI running directly | `http://localhost:8000` |
| Remote deployment | Your self-hosted HTTPS origin |

Set `API_BASE_URL` without `/api/v1` or a trailing slash. API documentation is at `/docs`
and `/redoc`; `/health` is outside the `/api/v1` prefix.

## 2. Authentication flow

1. Request a code with `POST /api/v1/auth/email/request` and JSON
   `{"email": "first.last_2026@ucentralasia.org"}`. HTTP 202 returns `message`,
   `expires_in`, `resend_after`, and `requires_password` (normally false).
   Only `@ucentralasia.org` and the reserved admin account are allowed (403 otherwise).
2. Verify with `POST /api/v1/auth/email/verify` and JSON containing the same
   `email` and the six-digit `code`. HTTP 200 returns
   `{"access_token": "<JWT>", "token_type": "bearer", "is_new_user": true}`;
   `is_new_user` is false for an existing profile. First sign-in creates a profile
   with a name derived from the email. Invalid/expired codes return 401, invalid
   input returns 422, excessive requests return 429, and email delivery failures
   return 503. Defaults: 10-minute expiry, five verification attempts, 60-second
   resend interval, and five requests per hour per email; configured with `OTP_*`.
3. The client stores the token in platform secure storage and restores it on startup.
4. Authenticated REST requests use `Authorization: Bearer <access_token>`.
5. Chat WebSockets use `?token=<access_token>`.

The reserved `uca_marketplace_admin@admin.com` account receives no email. Its
request returns `requires_password: true`; verification takes its password in
`code`. When its profile is absent or password hash is null, the first submitted
password is stored as its password. Initialize this account before public access;
see the backend deployment guide for the migration that resets its hash.
The former `/auth/register` and `/auth/login` endpoints are removed.

The backend signs JWTs with `JWT_SECRET` using HS256. Token lifetime is configured by
`JWT_EXPIRE_MINUTES` (default 1440 minutes). There is no refresh or server-side logout endpoint.
The client clears its session on sign-out or an authenticated REST 401, then returns to login.
Local sign-out does not revoke an already issued token on the server.

## 3. Error format (FastAPI)

Standard `HTTPException` JSON:

```json
{ "detail": "Item not found" }
```

Validation errors (422) use the default Pydantic shape:

```json
{ "detail": [{ "loc": ["body", "price"], "msg": "...", "type": "..." }] }
```

Common status codes: `400` bad request (e.g. acting on your own item), `401` missing/invalid
token (`WWW-Authenticate: Bearer` header included), `403` not the owner/participant, `404` not
found, `502`/`503` storage failures.

## 4. Endpoints

All paths below are prefixed with `/api/v1` unless noted otherwise. 🔒 = requires
`Authorization: Bearer <access_token>`.

### Health

| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/health` | — | DB connectivity + version info |

### Profiles

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/profiles/me` | 🔒 | Own profile (auth_id, email, avatar_url, items) |
| PUT | `/profiles/me` | 🔒 | Update `{ full_name?, avatar_url? }` (name 2–255 chars, URL ≤1024 chars) |
| GET | `/profiles/me/favorites` | 🔒 | Query: `limit` (1-100, default 10), `offset` → `ItemResponse[]` |
| GET | `/profiles/{user_id}` | — | Public profile (id, full_name, created_at, active items) |

### Items

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/items` | — | List/search active items. Query: `q`/`search`, `category`, `price_min`/`min_price`, `price_max`/`max_price`, `sort_by` (`date_desc`\|`price_asc`\|`price_desc`), `limit` (1-100), `offset` |
| POST | `/items` | 🔒 | Create item. Body: `ItemCreate` → 201 `ItemResponse` |
| GET | `/items/{item_id}` | — | Get one item |
| PUT | `/items/{item_id}` | 🔒 (seller only) | Partial update, any of `ItemUpdate` fields |
| DELETE | `/items/{item_id}` | 🔒 (seller or admin) | Permanently deletes the listing, managed images, and favorites; preserves chats/messages and marks removed photos as deleted |
| POST | `/items/{item_id}/favorite` | 🔒 | Add to favorites (400 if own item) |
| DELETE | `/items/{item_id}/favorite` | 🔒 | Remove from favorites |

### Chats

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/chats` | 🔒 | Start/reuse a chat room for an item. Body: `{ item_id, initial_message? }`. 400 if own item. Reuses a room for the same pair of participants, across items. → 201 `ChatRoomResponse` |
| GET | `/chats` | 🔒 | List rooms where user is buyer or seller, each with `last_message` |
| DELETE | `/chats/{room_id}` | 🔒 (participant) | Hide the room for the current user |
| GET | `/chats/{room_id}/messages` | 🔒 (participant) | Query: `limit` (1-100, default 50), `offset`. Oldest→newest |
| WS | `/chats/{room_id}/ws?token=<access_token>` | 🔒 (participant) | Real-time messaging — see §5 |

### Uploads

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/uploads/images` | 🔒 | Multipart field `file`. JPEG/PNG/GIF/WEBP only, ≤5MB. → 201 `{ "url": "..." }` |

## 5. WebSocket chat protocol

`GET wss://<host>/api/v1/chats/{room_id}/ws?token=<access_token>`

- Connection closes with code **1008** if `token` is missing/invalid, or the user isn't a
  participant in the room.
- Client → server: JSON `{ "text": "...", "image_url": "..." }` (`image_url` optional; a plain-text
  body is still accepted for backward compatibility and treated as `text`). `text` max 5000 chars.
  Server closes with code **1009** and sends `{"error": "..."}` if the limit is exceeded.
- Server → all room connections, on each message: JSON
  ```json
  { "id": "uuid", "room_id": "uuid", "sender_id": "uuid", "text": "...", "image_url": "...", "created_at": "2026-08-05T12:00:00Z" }
  ```
  `image_url` is `null` when the message has no attached photo.

## 6. Data shapes (Pydantic schemas)

```ts
ItemStatus = "active" | "sold" | "archived"

ItemBase {
  title: string          // 3-255 chars
  description?: string   // ≤2000 chars
  price: decimal         // >0, 2dp
  images: string[]        // default []
  category?: string       // ≤100 chars
}
ItemCreate extends ItemBase {}
ItemUpdate {                 // all fields optional
  title?, description?, price?, images?, category?, status?: ItemStatus
}
ItemResponse extends ItemBase {
  id: uuid
  seller_id: uuid
  status: ItemStatus
  created_at: datetime
  updated_at: datetime
}

ChatRoomCreate {
  item_id: uuid
  initial_message?: string   // 1-5000 chars
}
MessageResponse {
  id: uuid
  room_id: uuid
  sender_id: uuid
  text: string
  image_url?: string
  image_deleted: boolean  // true after the attached listing photo is deleted
  created_at: datetime
}
ChatRoomResponse {
  id: uuid
  item_id: uuid | null    // null after listing deletion
  buyer_id: uuid
  seller_id: uuid
  created_at: datetime
  updated_at: datetime
  item: ItemResponse | null
  last_message?: MessageResponse
}

ProfileUpdate { full_name?: string, avatar_url?: string }        // 2-255 chars
ProfileResponse {
  id: uuid
  auth_id: string
  email: string
  avatar_url?: string
  full_name: string
  created_at: datetime
  updated_at: datetime
  items: ItemResponse[]
}
ProfilePublicResponse {
  id: uuid
  email: string
  avatar_url?: string
  full_name: string
  created_at: datetime
  items: ItemResponse[]   // active only
}
```

All primary keys are UUIDs. Rooms are reused between the same two participants.

## 7. Storage and notifications

Uploaded image URLs are generated from the backend's `S3_PUBLIC_URL`. For emulator or physical-device use, configure this URL to a host reachable by that device; `localhost` refers to the
device itself. A typical URL is `http://<host>/storage/<bucket>/items/<object>`.

The current backend does not implement push notifications. Messages are delivered over active
WebSocket connections and loaded through message history when a room is opened.
