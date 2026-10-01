# Mobile API & Architecture Guide

Reference for the Flutter client. The self-hosted FastAPI backend provides authentication,
REST endpoints, and WebSocket chat under `/api/v1`. Images are stored in SeaweedFS through
its S3-compatible API and served through Caddy.

## 1. Base URLs

| Environment | Base URL |
|---|---|
| Docker Compose via Caddy | `http://localhost` |
| Android emulator via Caddy | `http://10.0.2.2` |
| FastAPI running directly | `http://localhost:8000` |
| Remote deployment | Your self-hosted HTTPS origin |

Set `API_BASE_URL` without `/api/v1` or a trailing slash. API documentation is at `/docs`
and `/redoc`; `/health` is outside the `/api/v1` prefix.

## 2. Authentication flow

1. Register with `POST /api/v1/auth/register` and JSON
   `{"email": "user@example.com", "password": "password123", "full_name": "Example User"}`,
   or log in with `POST /api/v1/auth/login` and JSON containing `email` and `password`.
2. Both endpoints return `{"access_token": "<JWT>", "token_type": "bearer"}`.
   Registration returns 201; login returns 200. Passwords must be 8–128 characters;
   full names must be 2–255 characters. Duplicate registration returns 409,
   invalid credentials return 401, and invalid input returns 422.
3. The client stores the token in platform secure storage and restores it on startup.
4. Authenticated REST requests use `Authorization: Bearer <access_token>`.
5. Chat WebSockets use `?token=<access_token>`.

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
| DELETE | `/items/{item_id}` | 🔒 (seller only) | Soft-delete (sets `status=archived`) |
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
  created_at: datetime
}
ChatRoomResponse {
  id: uuid
  item_id: uuid
  buyer_id: uuid
  seller_id: uuid
  created_at: datetime
  updated_at: datetime
  item: ItemResponse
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
