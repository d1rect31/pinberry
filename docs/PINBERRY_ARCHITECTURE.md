# Pinberry Architecture

Pinberry is a cross-platform Flutter visual bookmarking app powered by a **user-configured PocketBase** backend with an **optional Cloudflare Worker edge gateway**.

## High-Level Topology

```
Flutter App (Android / iOS / Web / Desktop)
   │
   ├── Dynamic ServerConfig (stored in FlutterSecureStorage)
   │     ├── Primary Server URL (HTTPS)
   │     └── Optional Local LAN URL (home Wi-Fi direct fast path)
   │
   ├── Option A: Direct PocketBase
   │     ├── Auth, CRUD, Realtime SSE, File API (/api/files/...)
   │     ├── Sharing falls back to OS file sharing (never leaks raw API URLs)
   │     └── AI auto-tagging cleanly disabled
   │
   └── Option B: PocketBase + Cloudflare Worker (worker/)
         ├── /api/pinberry/info   → capability discovery + X-Pinberry-Worker: 1
         ├── /api/autotag         → authenticated Workers AI vision tagging (2 MB cap)
         ├── /i/:pinId/:file      → edge-cached media & range-request video proxy
         ├── /p/:pinId, /a/:id    → public OpenGraph web fallback pages (hides origin IP)
         └── /*                   → reverse proxy to BACKEND_ORIGIN (blocks /_/ by default)
```

## Key Components
- **`lib/core/server_config.dart`**: Normalized `ServerConfig` and auto-detected `ServerCapabilities`.
- **`lib/core/pocketbase_client.dart`**: Startup & live `reconfigure()` client manager, health/latency/IP probe, and Worker capability discovery.
- **`lib/providers/server_config_provider.dart`**: Riverpod state for live server diagnostics, test connections, and switching servers.
- **`lib/widgets/server_config_sheet.dart`**: Login **Advanced** modal for editing primary and optional local LAN URLs.
- **`lib/widgets/server_details_sheet.dart`**: Settings **Server details** diagnostics & capability panel with safe **Change server** flow.
- **`worker/src/index.js`**: Hardened Cloudflare Worker gateway configured exclusively via environment secrets.
- **`server/pb_schema.json` & `server/docker-compose.yml`**: Turnkey self-hosting starter kit.
