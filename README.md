<p align="center">
  <img src="assets/images/logo_inapp_256.png" width="88" alt="Pinberry" />
</p>

<h1 align="center">Pinberry</h1>

<p align="center">
  Self-hosted visual bookmarking built with Flutter and PocketBase.
</p>

<p align="center">
  <a href="#quick-start">Quick Start</a> &middot;
  <a href="docs/SELF_HOSTING.md">Self-Hosting</a> &middot;
  <a href="docs/PINBERRY_ARCHITECTURE.md">Architecture</a> &middot;
  <a href="worker/src/index.js">Cloudflare Worker</a>
</p>

---

Pinberry is a private, Pinterest-style media library you run on your own hardware. Connect directly to any PocketBase instance, or put the optional Cloudflare Worker in front for web share previews, edge video caching, and AI auto-tagging.

## What it does

- **Masonry feed & discovery** — Variable-aspect-ratio photo and video grid with realtime updates, randomized refresh, filtering (newest, oldest, photos, videos, liked, albums), tag-based related pins, and case-insensitive search including Cyrillic.
- **Collections & interaction** — Organize pins into shared or private albums with 2x2 collage previews, batch multi-select editing, optimistic likes, comments, and a dedicated Favourites view backed by direct server queries.
- **Configurable backend & LAN mode** — Point the app at any PocketBase server under **Login → Advanced** with no rebuild required. Add an optional Local LAN URL for fast direct transfers on home Wi-Fi, and inspect provider, IP address, latency, and active capabilities in **Profile → Security → Server details**.
- **Optional edge gateway** — Add the Worker in `worker/` for Open Graph share links, cached range-request video streaming, and authenticated Workers AI tagging. Without it, the app falls back cleanly to direct PocketBase URLs and native file sharing.
- **Interface & themes** — Light and dark modes, OKLAB screen-space gradients with 6 presets and custom dual-color palettes, an optional tiled background pattern, cool-slate surfaces with directional glass outlines, and localized UI in English, Russian, and Chinese.

## Direct PocketBase vs. Cloudflare Worker

| Capability | Direct PocketBase | With Cloudflare Worker |
| :--- | :--- | :--- |
| Feed, albums, likes, comments | Supported | Supported |
| Photo & video streaming | Direct from PocketBase | Edge-cached via `/i/:id/:file` |
| Sharing | Native OS file sharing | Rich web previews via `/p/:id` and `/a/:id` |
| AI auto-tagging | Disabled gracefully | Authenticated Workers AI via `/api/autotag` |
| Admin UI (`/_/`) | Accessible on your host/LAN | Blocked on public edge by default |

## Quick Start

1. **Start your backend**

   Follow [`docs/SELF_HOSTING.md`](docs/SELF_HOSTING.md) to run PocketBase with [`server/docker-compose.yml`](server/docker-compose.yml), import [`server/pb_schema.json`](server/pb_schema.json), and optionally deploy the Worker in [`worker/`](worker/).

2. **Run the app**

   ```bash
   flutter pub get
   flutter run
   ```

   For private builds with a pre-filled default server URL, copy [`.env.example`](.env.example) to a gitignored `.env.local.json` and pass `--dart-define-from-file=.env.local.json`.

3. **Connect**

   Tap **Advanced** on the login screen, enter your PocketBase or Worker URL (and an optional Local LAN URL), test the connection, and sign in.

## Repository Layout

```text
lib/      Flutter client (screens, providers, models, theme, widgets)
server/   Docker Compose setup and PocketBase collection schema
worker/   Hardened Cloudflare Worker gateway, Wrangler config, and CI workflow
docs/     Self-hosting guide and client/gateway architecture notes
test/     Unit, widget, design system, navigation, and performance tests
```

## Development

```bash
flutter analyze
flutter test
```
