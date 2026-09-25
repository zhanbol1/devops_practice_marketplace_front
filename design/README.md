# Handoff: Барахолка — Marketplace App

## Overview
A mobile marketplace app prototype ("sell anything" flea-market app) covering registration/login, home feed, search & filters, listing detail, create-listing flow, chats, and profile. Built as an interactive HTML/React prototype inside an iPhone device frame.

## About the Design Files
The files in this bundle are **design references created in HTML** (a React-based prototype using inline styles) — they show intended look, layout, and behavior, not production code to copy directly. The task is to **recreate these designs in the target codebase's existing environment** (React Native, SwiftUI, Kotlin/Compose, Flutter, etc. — whatever the real app uses) using its established patterns, navigation, and component libraries. If no mobile stack exists yet, React Native or Flutter are reasonable defaults given the prototype's component structure.

## Fidelity
**High-fidelity (hifi).** Colors, typography, spacing, and interaction states below are final — recreate pixel-close using the target codebase's own component/styling system, not by embedding this HTML.

## Screens / Views

### 1. Auth (Login / Register)
- Purpose: sign in or create an account before entering the app.
- Layout: single column, left-aligned, padded 28px sides, starts ~88px from top (clears status bar).
- Components:
  - Brand mark: 56×56 circle, accent-pink fill, white "Б" glyph (Unbounded font, 26px), wordmark "Барахолка" (Unbounded, 30px), tagline "Продавай и покупай что угодно" (Work Sans, 14px, ~55% opacity text).
  - Login: two pill inputs (phone/email, password), 44px min-height, full width, primary button "Войти" (48px, pill, accent-pink fill, white text, Unbounded 15px), text link to switch to register.
  - Register: name/email/password inputs, primary button "Создать аккаунт", link back to login.
  - Toggling between modes swaps the form; no page navigation.

### 2. Feed (Home tab)
- Purpose: browse all listings, filter by category.
- Layout: header row (brand name left, notification bell icon button right), horizontal-scrolling category chip row, 2-column CSS grid of listing cards (12px gap).
- Card: square photo (1:1) with a circular favorite/heart toggle button top-right (overlaid), then padding 9-12px with price (Unbounded 15px, accent-pink-700 color), title (13px, truncated to one line), meta line "location · time posted" (11px, muted).
- Category chips: pill, unselected = light accent-2 (blue) tint bg + dark blue text; selected = solid accent-pink bg + white text.

### 3. Search tab
- Purpose: text search + filter listings.
- Layout: search input (pill, icon-left) + separate filter icon button that toggles a filter panel; category chip row; collapsible filter panel (condition: Any/New/Used as 3 segmented buttons + "Применить" button); result count label; 2-column results grid (same card as feed, without the favorite button).

### 4. Listing Detail (full-screen overlay, opened from a card)
- Layout: full-bleed square hero photo with a back-chevron button and favorite-heart button floating top-left/top-right over the photo; below: category + condition tag pills, big price (Unbounded 26px, accent-pink-700), title (16px), location/time meta; seller row (circular avatar with initial, name, star rating); description paragraph; a "location/map" placeholder block (diagonal yellow-striped pattern + pin icon + monospace label — replace with a real map/location preview); sticky bottom bar with price + "Написать продавцу" (message seller) button that opens the chat thread.

### 5. Create Listing (full-screen overlay flow, 2 steps, opened via the center "+" tab button)
- Step 1 — Photos & basics: header with close (X) + title + step indicator ("Шаг 1 из 2"); 4-square photo-upload grid; category chip picker; condition toggle (Новое / Б/у).
- Step 2 — Details: back button + title input + description textarea + price input + location input.
- Footer: "Назад" (step 2 only) + primary action button, label "Далее" on step 1, "Опубликовать" (Publish) on step 2. Publishing prepends the new listing to the feed, resets the form, and shows a success toast ("Объявление опубликовано!").

### 6. Chats tab
- List: avatar circle (colored, alternating pink/blue tint, initial letter) + name + timestamp, listing title as a muted subtitle, last message preview (truncated), unread dot indicator.
- Thread (full-screen overlay): header with back + avatar + name; pinned mini listing-preview strip (thumbnail + title + price) below header; scrollable message bubbles (mine = right-aligned solid accent-pink bubble, white text; theirs = left-aligned light surface bubble); bottom input bar with text field + circular send button.

### 7. Profile tab
- Header: avatar circle with initial, name, star rating + review count, "Изменить" (edit) ghost button with pencil icon.
- Stats row: 3 cards — "Объявления" (listings count, pink tint), "Продано" (sold count, blue tint), "Отзывы" (review count, pink tint).
- Segmented control: Мои товары / Избранное / Отзывы — switches the list below (own listings grid / favorited listings grid / empty-state text "Пока нет отзывов").
- Settings list: "Уведомления" row, "Выйти" (logout, returns to Auth screen) row — both simple icon + label rows.

### Bottom tab bar (persistent across Feed/Search/Chats/Profile, hidden on overlays)
5 items: Лента (home icon), Поиск (search icon), a raised circular accent "+" button (Create — center, elevated, own drop shadow), Чаты (message icon, shows a small unread dot when any chat is unread), Профиль (user icon). Active tab icon/label color = accent-pink; inactive = body text color.

## Interactions & Behavior
- Auth → tapping "Войти"/"Создать аккаунт" enters the app on the Feed tab (no real validation in the prototype).
- Tab bar switches the visible tab; state (search text, filters, category) persists per tab.
- Tapping a card opens Listing Detail as a full-screen overlay (covers tab bar); back chevron closes it.
- Heart/favorite button toggles favorited state; stops click propagation so it doesn't also open the detail screen.
- "Написать продавцу" opens/creates a chat thread for that listing and switches to the Chats tab.
- Create flow: step 1 → step 2 → publish; X or the flow's cancel always available; publishing shows a 2.2s auto-dismissing toast near the bottom.
- Chat thread: typing + send appends a right-aligned bubble; opening a chat marks it read (removes the unread dot).
- No animations beyond a simple toast fade/slide-in (0.25s ease-out) and default tap feedback — keep transitions snappy (150–250ms) in the real implementation.

## State Management
- `screen`: `auth` | `app`
- `authMode`: `login` | `register`
- `tab`: `feed` | `search` | `chats` | `profile`
- `activeCategory`, `searchQuery`, `filterCondition`, `filtersOpen`
- `listings[]` (id, title, price, category, condition, location, time, description, mine, favorited-derived)
- `favorites` map (listingId → boolean)
- `chats[]` (id, listingId, name, avatar, unread, messages[])
- `detailId` (open listing detail), `chatId` (open chat thread)
- Create-listing draft: `createStep`, `newCategory`, `newCondition`, `newTitle`, `newDesc`, `newPrice`, `newLocation`
- `profileTab`: `listings` | `favorites` | `reviews`
- Toast: `toastMessage`, `toastVisible` (auto-hide timer)

## Design Tokens

### Colors (bold pop-art palette, light background)
- Background: `#ffffff` · Surface (cards): `#f5f4ff` · Text: `#15121c`
- Divider/border (solid, used at 1px for a crisp outline look): `#15121c`
- Accent (primary, pink/red): base `#ff2e63` — ramp 100 `#ffe3ec`, 200 `#ffc2d6`, 300 `#ff9fbf`, 400 `#ff6e9c`, 500 `#ff2e63`, 600 `#e01952`, 700 `#b8123f`, 800 `#8c0e31`, 900 `#5c0921`
- Accent-2 (secondary, electric blue): base `#2f5cff` — ramp 100 `#e4ebff`, 200 `#c2d2ff`, 300 `#9cb4ff`, 400 `#6e8bff`, 500 `#2f5cff`, 600 `#1e45e0`, 700 `#1533b3`, 800 `#102686`, 900 `#0a1a5c`
- Yellow accent (used for the map/location placeholder stripe pattern): `#ffe14d` / `#ffd400`

### Typography
- Headings: **Unbounded**, weight 800 (Google Font, has Cyrillic support)
- Body: **Work Sans**, weights 400/600/700 (Google Font)

### Spacing / Radius / Shadow
- Radius: sm 8px, md 12px, lg 20px (cards use `lg × 1.15` ≈ 23px); buttons/inputs are full pills (`border-radius: 999px`)
- Shadow (hard/offset, no blur — pop-art style): sm `2px 2px 0 #15121c`, md `4px 4px 0 #15121c`, lg `6px 6px 0 #15121c`

## Assets
- No photographs — every image slot is a placeholder ("фото товара" / "Фото 1-4") the real app should fill with actual product photos.
- Icons are hand-drawn inline SVGs approximating the Lucide icon set (home, search, plus, message-circle, user, heart, star, map-pin, chevron-left, camera, x, check, bell, send, edit) at stroke-width ~2.2–2.75 — swap for the target codebase's real icon library.

## Files
- `Barakholka App.dc.html` — the full interactive prototype (all screens, states, and styling described above).
