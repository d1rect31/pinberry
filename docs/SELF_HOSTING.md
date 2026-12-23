# Self-Hosting Pinberry

Pinberry connects to your own **PocketBase** instance. Optionally, you can place the included **Cloudflare Worker** in front of PocketBase to unlock edge video caching, rich web share previews (`/p/:id`, `/a/:id`), and Workers AI vision auto-tagging — without exposing your origin server IP.

---

## 1. Host PocketBase

Pick whichever hosting option suits you:

### Option A — Docker / VPS / Synology Container Manager (Recommended)
1. Copy `server/docker-compose.yml` to your server or NAS.
2. Start it:
   ```bash
   docker compose up -d
   ```
3. Open `http://<your-server>:8090/_/` in your browser and create your superuser admin account.
4. Expose PocketBase securely over HTTPS (using Caddy, Nginx Proxy Manager, Cloudflare Tunnel, or Synology Reverse Proxy).

### Option B — Managed Hosting (PocketHost / Fly.io / Railway)
- Deploy a PocketBase instance on any host that provides an HTTPS URL and persistent storage.

---

## 2. Import the Schema & Create Users

1. In PocketBase Admin (`/_/`), go to **Settings → Import collections**.
2. Paste or upload [`server/pb_schema.json`](../server/pb_schema.json) and confirm the import.
   *(If PocketBase prompts to match the `pins` relation ID on `albums`, `likes`, or `comments`, accept the auto-resolved relation.)*
3. Under **Collections → users**, create accounts for yourself and anyone you want to invite.
4. *(Optional, for Cloudflare Worker share previews)* Create a dedicated low-privilege viewer user account inside `users` (e.g., for read-only `/p/` and `/a/` rendering).

---

## 3. Deploy the Optional Cloudflare Worker

Skip this step if you only need direct PocketBase! Pinberry automatically detects whether a Worker is present:
- **Direct PocketBase (no Worker):** photos and videos load directly, sharing sends the actual media file via the OS share sheet (never exposing raw API URLs), and AI auto-tagging is cleanly disabled.
- **With Cloudflare Worker:** unlocks `/p/` and `/a/` OpenGraph share links, `/i/` edge video caching, and authenticated `/api/autotag` Workers AI vision tagging.

### Deploy via Wrangler CLI
```bash
cd worker
npx wrangler login
npx wrangler secret put BACKEND_ORIGIN   # e.g. https://pb.yourdomain.com
npx wrangler secret put PB_IDENTITY      # read-only viewer user email/username
npx wrangler secret put PB_PASSWORD      # password for that viewer user
# Optional (only if you want verified Android HTTPS App Links):
# npx wrangler secret put ANDROID_SHA256_CERT
npx wrangler deploy
```

### Auto-Deploy via GitHub Actions
Add these secrets to your GitHub repository (**Settings → Secrets and variables → Actions**):
- `CLOUDFLARE_API_TOKEN`
- `CLOUDFLARE_ACCOUNT_ID`

Whenever changes are pushed under `worker/`, `.github/workflows/deploy-worker.yml` deploys them automatically.

---

## 4. Connect the Pinberry App

1. Open Pinberry on your phone or desktop.
2. On the login screen, tap the muted **`Advanced`** link below the sign-in button (or tap **Sign In** — it opens automatically if no server is configured yet).
3. Enter:
   - **Server URL:** your HTTPS PocketBase or Cloudflare Worker URL (e.g., `https://pinberry.example.com`).
   - **Local LAN URL (optional):** direct HTTP address on your home Wi-Fi (e.g., `http://192.168.1.50:8090`). Pinberry only probes this address if you fill it in.
4. Tap **Test connection** to verify latency and auto-detected capabilities, then tap **Save**.
5. After signing in, open **Profile → Security → Server details** to inspect the active connection, resolved IP, provider, capabilities, or switch servers.

---

## 5. Optional: Private Pre-Configured Builds

If you build APKs for personal use and want your server pre-filled without storing it in Git:

1. Copy `.env.example` to `.env.local.json` (gitignored automatically):
   ```json
   {
     "DEFAULT_SERVER_URL": "https://your-gateway.workers.dev",
     "DEFAULT_LOCAL_URL": "http://192.168.1.50:8090"
   }
   ```
2. Build with:
   ```bash
   flutter build apk --release --dart-define-from-file=.env.local.json
   ```

Public builds omit `--dart-define-from-file` and contain zero hardcoded URLs.

### Optional: Android Verified HTTPS App Links
If you want `https://your-worker.workers.dev/p/...` links to open directly inside Pinberry on Android, add an `<intent-filter android:autoVerify="true">` block to `android/app/src/main/AndroidManifest.xml` and set `ANDROID_SHA256_CERT` in your Cloudflare Worker secrets.
