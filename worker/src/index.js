const BOT_USER_AGENTS =
  /bot|crawl|slurp|spider|mediapartners|facebookexternalhit|whatsapp|telegrambot|twitterbot|discordbot|slackbot|applebot|linkedinbot/i;

const MAX_AUTOTAG_BYTES = 2 * 1024 * 1024; // 2 MB
const SAFE_ID_RE = /^[a-zA-Z0-9_-]{1,32}$/;
const SAFE_FILENAME_RE = /^[a-zA-Z0-9_.-]+$/;

function escapeHtml(str) {
  if (!str) return "";
  return String(str)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#039;");
}

function getBackendOrigin(env) {
  const raw = env?.BACKEND_ORIGIN || "";
  return raw.replace(/\/+$/, "");
}

function withWorkerHeaders(headers) {
  headers.set("X-Pinberry-Worker", "1");
  return headers;
}

let cachedPbToken = null;
let cachedPbTokenExpiresAt = 0;

async function getPbAuthToken(env, backendOrigin) {
  const now = Date.now();
  if (cachedPbToken && now < cachedPbTokenExpiresAt) {
    return cachedPbToken;
  }

  const identity = env?.PB_IDENTITY;
  const password = env?.PB_PASSWORD;
  if (!identity || !password) {
    return null;
  }

  try {
    const res = await fetch(
      `${backendOrigin}/api/collections/users/auth-with-password`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "User-Agent": "Pinberry-Edge-Worker/1.0",
          Host: new URL(backendOrigin).host,
        },
        body: JSON.stringify({ identity, password }),
      }
    );

    if (!res.ok) {
      console.error(`[PB Auth] Auth failed with HTTP ${res.status}`);
      return null;
    }

    const data = await res.json();
    if (data?.token) {
      cachedPbToken = data.token;
      cachedPbTokenExpiresAt = now + 6 * 24 * 60 * 60 * 1000;
      return cachedPbToken;
    }
  } catch (err) {
    console.error("[PB Auth] Error authenticating:", err);
  }
  return null;
}

async function fetchFromPb(endpoint, env, backendOrigin) {
  let token = await getPbAuthToken(env, backendOrigin);
  const headers = {
    Host: new URL(backendOrigin).host,
    "User-Agent": "Pinberry-Edge-Worker/1.0",
  };
  if (token) {
    headers["Authorization"] = `Bearer ${token}`;
  }

  let res = await fetch(`${backendOrigin}${endpoint}`, { headers });

  if ((res.status === 401 || res.status === 403) && token) {
    cachedPbToken = null;
    token = await getPbAuthToken(env, backendOrigin);
    if (token) {
      headers["Authorization"] = `Bearer ${token}`;
      res = await fetch(`${backendOrigin}${endpoint}`, { headers });
    }
  }

  return res;
}

async function verifyUserBearerToken(request, backendOrigin) {
  const authHeader = request.headers.get("Authorization") || "";
  if (!authHeader.startsWith("Bearer ")) {
    return false;
  }
  const token = authHeader.slice(7).trim();
  if (!token) return false;

  try {
    const res = await fetch(
      `${backendOrigin}/api/collections/users/auth-refresh`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          Host: new URL(backendOrigin).host,
          "User-Agent": "Pinberry-Edge-Worker/1.0",
        },
      }
    );
    return res.ok;
  } catch (_) {
    return false;
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const backendOrigin = getBackendOrigin(env);

    // --- CORS Preflight Handling ---
    if (request.method === "OPTIONS") {
      return new Response(null, {
        headers: withWorkerHeaders(
          new Headers({
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Methods":
              "GET, HEAD, POST, PUT, PATCH, DELETE, OPTIONS",
            "Access-Control-Allow-Headers":
              "Content-Type, Authorization, Range",
            "Access-Control-Expose-Headers":
              "Content-Range, Accept-Ranges, Content-Length, X-Pinberry-Worker",
          })
        ),
      });
    }

    // ==========================================
    // 0. ENDPOINT: /api/pinberry/info (Capability Discovery)
    // ==========================================
    if (url.pathname === "/api/pinberry/info" && request.method === "GET") {
      return new Response(
        JSON.stringify({
          service: "pinberry-worker",
          version: "1.0",
          features: {
            shareLinks: true,
            edgeVideo: true,
            aiTagging: Boolean(env?.AI),
          },
        }),
        {
          status: 200,
          headers: withWorkerHeaders(
            new Headers({
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
              "Access-Control-Expose-Headers": "X-Pinberry-Worker",
              "Cache-Control": "no-store",
            })
          ),
        }
      );
    }

    if (!backendOrigin) {
      return new Response(
        JSON.stringify({
          error: "Worker is missing BACKEND_ORIGIN secret.",
        }),
        {
          status: 500,
          headers: withWorkerHeaders(
            new Headers({
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
            })
          ),
        }
      );
    }

    // ==========================================
    // 1. ENDPOINT: /api/autotag (Authenticated Workers AI)
    // ==========================================
    if (url.pathname === "/api/autotag" && request.method === "POST") {
      const isAuthed = await verifyUserBearerToken(request, backendOrigin);
      if (!isAuthed) {
        return new Response(JSON.stringify({ error: "Unauthorized" }), {
          status: 401,
          headers: withWorkerHeaders(
            new Headers({
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
            })
          ),
        });
      }

      if (!env?.AI) {
        return new Response(
          JSON.stringify({ error: "Workers AI binding is not configured", tags: [] }),
          {
            status: 501,
            headers: withWorkerHeaders(
              new Headers({
                "Content-Type": "application/json",
                "Access-Control-Allow-Origin": "*",
              })
            ),
          }
        );
      }

      try {
        const contentLength = Number(request.headers.get("Content-Length") || 0);
        if (contentLength > MAX_AUTOTAG_BYTES) {
          return new Response(
            JSON.stringify({ error: "Image exceeds 2 MB limit", tags: [] }),
            {
              status: 413,
              headers: withWorkerHeaders(
                new Headers({
                  "Content-Type": "application/json",
                  "Access-Control-Allow-Origin": "*",
                })
              ),
            }
          );
        }

        const imageBuffer = await request.arrayBuffer();
        if (!imageBuffer || imageBuffer.byteLength === 0) {
          return new Response(JSON.stringify({ error: "No image provided" }), {
            status: 400,
            headers: withWorkerHeaders(
              new Headers({
                "Content-Type": "application/json",
                "Access-Control-Allow-Origin": "*",
              })
            ),
          });
        }
        if (imageBuffer.byteLength > MAX_AUTOTAG_BYTES) {
          return new Response(
            JSON.stringify({ error: "Image exceeds 2 MB limit", tags: [] }),
            {
              status: 413,
              headers: withWorkerHeaders(
                new Headers({
                  "Content-Type": "application/json",
                  "Access-Control-Allow-Origin": "*",
                })
              ),
            }
          );
        }

        const visionPrompt =
          "Generate 5 to 7 accurate tags describing the overall mood, atmosphere, setting, lighting, and visual style of this image. Focus on descriptive scene vibes and aesthetics rather than isolated basic objects (avoid single nouns like person, wall, chair). Return ONLY a comma-separated list of lowercase tags.";
        const imageArray = [...new Uint8Array(imageBuffer)];

        let response;
        try {
          response = await env.AI.run("@cf/meta/llama-3.2-11b-vision-instruct", {
            prompt: visionPrompt,
            image: imageArray,
            max_tokens: 32,
          });
        } catch (aiErr) {
          if (
            aiErr.message &&
            (aiErr.message.includes("5016") || aiErr.message.includes("agree"))
          ) {
            await env.AI.run("@cf/meta/llama-3.2-11b-vision-instruct", {
              prompt: "agree",
            });
            response = await env.AI.run(
              "@cf/meta/llama-3.2-11b-vision-instruct",
              {
                prompt: visionPrompt,
                image: imageArray,
                max_tokens: 32,
              }
            );
          } else {
            throw aiErr;
          }
        }

        const rawText = response?.response || response?.description || "";
        const tags = rawText
          .split(/[,;\n]/)
          .map((t) =>
            t
              .trim()
              .toLowerCase()
              .replace(/^[#\.\-\*\s]+/, "")
              .replace(/[^\p{L}\p{N}\s\-_]/gu, "")
          )
          .filter((t) => t.length > 1)
          .slice(0, 12);

        return new Response(JSON.stringify({ tags }), {
          status: 200,
          headers: withWorkerHeaders(
            new Headers({
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
            })
          ),
        });
      } catch (err) {
        const status = err.message?.includes("quota") ? 429 : 500;
        return new Response(JSON.stringify({ error: "Auto-tagging failed", tags: [] }), {
          status,
          headers: withWorkerHeaders(
            new Headers({
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
            })
          ),
        });
      }
    }

    // ==========================================
    // 2. ENDPOINT: /.well-known/assetlinks.json (Optional Android App Links)
    // ==========================================
    if (url.pathname === "/.well-known/assetlinks.json") {
      const fingerprint = (env?.ANDROID_SHA256_CERT || "").trim();
      const packageName = (env?.ANDROID_PACKAGE_NAME || "com.pinberry.pinberry").trim();
      const payload = fingerprint
        ? [
            {
              relation: ["delegate_permission/common.handle_all_urls"],
              target: {
                namespace: "android_app",
                package_name: packageName,
                sha256_cert_fingerprints: [fingerprint],
              },
            },
          ]
        : [];

      return new Response(JSON.stringify(payload), {
        headers: {
          "Content-Type": "application/json",
          "Access-Control-Allow-Origin": "*",
        },
      });
    }

    // ==========================================
    // 3. ENDPOINT: /p/:pinId or /pin/:pinId (Public Share Preview)
    // ==========================================
    const pinMatch = url.pathname.match(/^\/(?:p|pin)\/([a-zA-Z0-9_-]{1,32})\/?$/);
    if (pinMatch) {
      const pinId = pinMatch[1];
      const userAgent = request.headers.get("User-Agent") || "";
      const isBot = BOT_USER_AGENTS.test(userAgent);

      try {
        const pbRes = await fetchFromPb(
          `/api/collections/pins/records/${encodeURIComponent(pinId)}?expand=user`,
          env,
          backendOrigin
        );

        if (!pbRes.ok) {
          return new Response(
            renderNotFoundHtml(
              "Pin Not Found",
              "This pin may have been removed or is no longer available."
            ),
            {
              status: 404,
              headers: { "Content-Type": "text/html; charset=utf-8" },
            }
          );
        }

        const pin = await pbRes.json();
        if (pin.hidden === true) {
          return new Response(
            renderNotFoundHtml(
              "Pin Not Found",
              "This pin may have been removed or is no longer available."
            ),
            {
              status: 404,
              headers: { "Content-Type": "text/html; charset=utf-8" },
            }
          );
        }

        const title = pin.title || "Pin on Pinberry";
        const description = pin.description || "View this pin on Pinberry.";
        const authorName =
          pin.expand?.user?.displayName ||
          pin.expand?.user?.name ||
          pin.expand?.user?.username ||
          "Pinberry User";
        const authorAvatar = pin.expand?.user?.avatar
          ? `${url.origin}/api/files/_pb_users_auth_/${encodeURIComponent(
              pin.expand.user.id
            )}/${encodeURIComponent(pin.expand.user.avatar)}`
          : "";

        const isVideo =
          pin.mediaType === "video" || (pin.video && pin.video.length > 0);
        const mediaFilename = isVideo ? pin.video : pin.photo;
        const mediaUrl = `${url.origin}/i/${encodeURIComponent(
          pin.id
        )}/${encodeURIComponent(mediaFilename)}`;
        const thumbUrl = pin.photo
          ? `${url.origin}/i/${encodeURIComponent(pin.id)}/${encodeURIComponent(
              pin.photo
            )}`
          : mediaUrl;
        const appDeepLink = `pinberry://pin/${encodeURIComponent(pin.id)}`;
        const tags = (pin.tags || "")
          .split(",")
          .map((t) => t.trim())
          .filter(Boolean);

        if (isBot) {
          const safeThumb = escapeHtml(thumbUrl);
          const safeMedia = escapeHtml(mediaUrl);
          const botHtml = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>${escapeHtml(title)} - Pinberry</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta property="og:site_name" content="Pinberry">
  <meta property="og:type" content="${isVideo ? "video.other" : "article"}">
  <meta property="og:title" content="${escapeHtml(title)}">
  <meta property="og:description" content="${escapeHtml(description)}">
  <meta property="og:image" content="${safeThumb}">
  <meta property="og:image:secure_url" content="${safeThumb}">
  ${
    isVideo
      ? `<meta property="og:video" content="${safeMedia}">\n  <meta property="og:video:type" content="video/mp4">`
      : ""
  }
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="${escapeHtml(title)}">
  <meta name="twitter:description" content="${escapeHtml(description)}">
  <meta name="twitter:image" content="${safeThumb}">
</head>
<body></body>
</html>`;
          return new Response(botHtml, {
            headers: { "Content-Type": "text/html; charset=utf-8" },
          });
        }

        const html = renderPinWebFallbackHtml({
          title,
          description,
          authorName,
          authorAvatar,
          isVideo,
          mediaUrl,
          thumbUrl,
          appDeepLink,
          tags,
        });

        return new Response(html, {
          headers: { "Content-Type": "text/html; charset=utf-8" },
        });
      } catch (_) {
        return new Response(
          renderNotFoundHtml("Error", "Unable to load pin details."),
          {
            status: 500,
            headers: { "Content-Type": "text/html; charset=utf-8" },
          }
        );
      }
    }

    // ==========================================
    // 4. ENDPOINT: /a/:albumId or /album/:albumId (Public Album Preview)
    // ==========================================
    const albumMatch = url.pathname.match(
      /^\/(?:a|album)\/([a-zA-Z0-9_-]{1,32})\/?$/
    );
    if (albumMatch) {
      const albumId = albumMatch[1];
      const userAgent = request.headers.get("User-Agent") || "";
      const isBot = BOT_USER_AGENTS.test(userAgent);

      try {
        const pbRes = await fetchFromPb(
          `/api/collections/albums/records/${encodeURIComponent(
            albumId
          )}?expand=pins,user`,
          env,
          backendOrigin
        );

        if (!pbRes.ok) {
          return new Response(
            renderNotFoundHtml(
              "Album Not Found",
              "This album may have been removed or is no longer available."
            ),
            {
              status: 404,
              headers: { "Content-Type": "text/html; charset=utf-8" },
            }
          );
        }

        const album = await pbRes.json();
        if (album.hidden === true) {
          return new Response(
            renderNotFoundHtml(
              "Album Not Found",
              "This album may have been removed or is no longer available."
            ),
            {
              status: 404,
              headers: { "Content-Type": "text/html; charset=utf-8" },
            }
          );
        }

        const title = album.title || "Album on Pinberry";
        const description = album.description || "Collection on Pinberry.";
        const authorName =
          album.expand?.user?.displayName ||
          album.expand?.user?.name ||
          album.expand?.user?.username ||
          "Pinberry User";
        const pins = (album.expand?.pins || []).filter((p) => p.hidden !== true);
        const coverPin = pins.find((p) => p.photo) || pins[0];
        const coverThumb = coverPin?.photo
          ? `${url.origin}/i/${encodeURIComponent(
              coverPin.id
            )}/${encodeURIComponent(coverPin.photo)}`
          : "";
        const appDeepLink = `pinberry://album/${encodeURIComponent(album.id)}`;

        if (isBot) {
          const safeCover = escapeHtml(coverThumb);
          const botHtml = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>${escapeHtml(title)} - Pinberry</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta property="og:site_name" content="Pinberry">
  <meta property="og:type" content="article">
  <meta property="og:title" content="${escapeHtml(title)} (${pins.length} pins)">
  <meta property="og:description" content="${escapeHtml(description)}">
  ${
    safeCover
      ? `<meta property="og:image" content="${safeCover}">\n  <meta property="og:image:secure_url" content="${safeCover}">`
      : ""
  }
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="${escapeHtml(title)}">
  <meta name="twitter:description" content="${escapeHtml(description)}">
  ${safeCover ? `<meta name="twitter:image" content="${safeCover}">` : ""}
</head>
<body></body>
</html>`;
          return new Response(botHtml, {
            headers: { "Content-Type": "text/html; charset=utf-8" },
          });
        }

        const html = renderAlbumWebFallbackHtml({
          title,
          description,
          authorName,
          pins,
          appDeepLink,
          origin: url.origin,
        });

        return new Response(html, {
          headers: { "Content-Type": "text/html; charset=utf-8" },
        });
      } catch (_) {
        return new Response(
          renderNotFoundHtml("Error", "Unable to load album details."),
          {
            status: 500,
            headers: { "Content-Type": "text/html; charset=utf-8" },
          }
        );
      }
    }

    // ==========================================
    // 5. ENDPOINT: /i/<pinId>/<filename> (Asset & Video Streaming Proxy)
    // ==========================================
    const mediaMatch = url.pathname.match(/^\/i\/([^/]+)\/([^/]+)$/);
    if (mediaMatch) {
      const [, rawPinId, rawFilename] = mediaMatch;
      const pinId = decodeURIComponent(rawPinId);
      const filename = decodeURIComponent(rawFilename);

      if (
        !SAFE_ID_RE.test(pinId) ||
        !SAFE_FILENAME_RE.test(filename) ||
        filename.includes("..")
      ) {
        return new Response(JSON.stringify({ error: "Invalid media path" }), {
          status: 400,
          headers: { "Content-Type": "application/json" },
        });
      }

      const pocketbaseUrl = `${backendOrigin}/api/files/pins/${encodeURIComponent(
        pinId
      )}/${encodeURIComponent(filename)}`;
      const hasAuth = request.headers.has("Authorization");
      const CACHE_SECONDS = 2592000;

      const originHeaders = new Headers();
      if (request.headers.has("Range")) {
        originHeaders.set("Range", request.headers.get("Range"));
      }
      if (request.headers.has("If-Range")) {
        originHeaders.set("If-Range", request.headers.get("If-Range"));
      }
      if (hasAuth) {
        originHeaders.set("Authorization", request.headers.get("Authorization"));
      }
      originHeaders.set("Host", new URL(backendOrigin).host);

      const fetchOptions = {
        method: request.method,
        headers: originHeaders,
      };
      if (!hasAuth) {
        fetchOptions.cf = {
          cacheTtl: CACHE_SECONDS,
          cacheEverything: true,
        };
      }

      const originResponse = await fetch(pocketbaseUrl, fetchOptions);
      const headers = new Headers(originResponse.headers);
      headers.set("Access-Control-Allow-Origin", "*");
      headers.set("Access-Control-Allow-Methods", "GET, HEAD, OPTIONS");
      headers.set(
        "Access-Control-Allow-Headers",
        "Content-Type, Authorization, Range"
      );
      headers.set(
        "Access-Control-Expose-Headers",
        "Content-Range, Accept-Ranges, Content-Length, X-Pinberry-Worker"
      );
      headers.set(
        "Cache-Control",
        hasAuth
          ? "private, no-store"
          : `public, max-age=${CACHE_SECONDS}, immutable`
      );
      headers.delete("set-cookie");
      headers.delete("server");
      withWorkerHeaders(headers);

      return new Response(originResponse.body, {
        status: originResponse.status,
        statusText: originResponse.statusText,
        headers,
      });
    }

    // Block PocketBase admin UI on public edge unless explicitly allowed
    if (
      (url.pathname === "/_" || url.pathname.startsWith("/_/")) &&
      env?.ALLOW_ADMIN_PROXY !== "true"
    ) {
      return new Response(JSON.stringify({ error: "Admin UI is disabled on public gateway" }), {
        status: 403,
        headers: withWorkerHeaders(
          new Headers({ "Content-Type": "application/json" })
        ),
      });
    }

    // ==========================================
    // 6. BACKEND TUNNEL (PocketBase Reverse Proxy)
    // ==========================================
    const targetUrl = new URL(url.pathname + url.search, backendOrigin);
    const originHeaders = new Headers(request.headers);
    originHeaders.set("Host", targetUrl.host);
    originHeaders.set("X-Forwarded-Host", url.host);
    originHeaders.set("X-Forwarded-Proto", url.protocol.replace(":", ""));

    try {
      const hasBody = request.method !== "GET" && request.method !== "HEAD";
      const originResponse = await fetch(targetUrl.toString(), {
        method: request.method,
        headers: originHeaders,
        body: hasBody ? request.body : undefined,
        redirect: "follow",
      });

      const responseHeaders = new Headers(originResponse.headers);
      responseHeaders.set("Access-Control-Allow-Origin", "*");
      responseHeaders.set(
        "Access-Control-Allow-Methods",
        "GET, HEAD, POST, PUT, PATCH, DELETE, OPTIONS"
      );
      responseHeaders.set(
        "Access-Control-Allow-Headers",
        "Content-Type, Authorization, Range"
      );
      responseHeaders.set(
        "Access-Control-Expose-Headers",
        "Content-Range, Accept-Ranges, Content-Length, X-Pinberry-Worker"
      );
      withWorkerHeaders(responseHeaders);

      return new Response(originResponse.body, {
        status: originResponse.status,
        statusText: originResponse.statusText,
        headers: responseHeaders,
      });
    } catch (_) {
      return new Response(
        JSON.stringify({ error: "Backend tunnel connection failed" }),
        {
          status: 502,
          headers: withWorkerHeaders(
            new Headers({
              "Content-Type": "application/json",
              "Access-Control-Allow-Origin": "*",
            })
          ),
        }
      );
    }
  },
};

// ==========================================
// HTML TEMPLATE RENDERERS (Escaped Web Fallback)
// ==========================================

function renderPinWebFallbackHtml({
  title,
  description,
  authorName,
  authorAvatar,
  isVideo,
  mediaUrl,
  thumbUrl,
  appDeepLink,
  tags,
}) {
  const safeMediaUrl = escapeHtml(mediaUrl);
  const safeThumbUrl = escapeHtml(thumbUrl);
  const safeAvatarUrl = escapeHtml(authorAvatar);
  const safeDeepLink = escapeHtml(appDeepLink);

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>${escapeHtml(title)} - Pinberry</title>
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
  <meta property="og:site_name" content="Pinberry">
  <meta property="og:title" content="${escapeHtml(title)}">
  <meta property="og:description" content="${escapeHtml(description)}">
  <meta property="og:image" content="${safeThumbUrl}">
  <style>
    :root {
      --bg: #0C0D10;
      --card-bg: #181A20;
      --text-main: #F1F3F7;
      --text-muted: #9BA2B0;
      --primary: #E60023;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      background-color: var(--bg);
      color: var(--text-main);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      min-height: 100vh;
      display: flex;
      flex-direction: column;
    }
    header {
      display: flex;
      align-items: center;
      justify-content: space-between;
      padding: 12px 20px;
      background: rgba(19, 21, 26, 0.85);
      backdrop-filter: blur(12px);
      position: sticky;
      top: 0;
      z-index: 100;
    }
    .brand {
      color: var(--text-main);
      text-decoration: none;
      font-weight: 600;
      font-size: 1.05rem;
    }
    .btn-open {
      background: var(--primary);
      color: white;
      text-decoration: none;
      padding: 8px 16px;
      border-radius: 999px;
      font-size: 0.88rem;
      font-weight: 600;
      display: inline-flex;
      align-items: center;
      justify-content: center;
    }
    main {
      flex: 1;
      max-width: 820px;
      width: 100%;
      margin: 20px auto;
      padding: 0 16px 40px;
      display: flex;
      flex-direction: column;
      gap: 16px;
    }
    .media-card {
      background: var(--card-bg);
      border-radius: 16px;
      overflow: hidden;
      display: flex;
      align-items: center;
      justify-content: center;
      max-height: 80vh;
    }
    .media-card img, .media-card video {
      max-width: 100%;
      max-height: 80vh;
      object-fit: contain;
      display: block;
    }
    .details-card {
      background: var(--card-bg);
      border-radius: 16px;
      padding: 20px;
      display: flex;
      flex-direction: column;
      gap: 12px;
    }
    .title { font-size: 1.35rem; font-weight: 600; line-height: 1.3; }
    .desc { color: var(--text-muted); font-size: 0.95rem; line-height: 1.5; white-space: pre-wrap; }
    .tags { display: flex; flex-wrap: wrap; gap: 8px; }
    .tag {
      background: #21242D;
      padding: 4px 10px;
      border-radius: 8px;
      font-size: 0.8rem;
      color: var(--text-muted);
    }
    .author-row { display: flex; align-items: center; gap: 12px; padding-top: 8px; }
    .avatar {
      width: 36px;
      height: 36px;
      border-radius: 50%;
      background: #21242D;
      display: flex;
      align-items: center;
      justify-content: center;
      font-weight: 600;
      object-fit: cover;
    }
    .actions-bar { display: flex; gap: 8px; margin-top: 8px; }
    .btn-action {
      background: #21242D;
      color: var(--text-main);
      border: none;
      padding: 10px 16px;
      border-radius: 12px;
      font-size: 0.9rem;
      font-weight: 500;
      cursor: pointer;
    }
  </style>
</head>
<body>
  <header>
    <a href="/" class="brand">Pinberry</a>
    <a href="${safeDeepLink}" class="btn-open">Open in App</a>
  </header>
  <main>
    <div class="media-card">
      ${
        isVideo
          ? `<video src="${safeMediaUrl}" poster="${safeThumbUrl}" controls playsinline autoplay loop muted></video>`
          : `<img src="${safeMediaUrl}" alt="${escapeHtml(title)}" loading="lazy">`
      }
    </div>
    <div class="details-card">
      ${title ? `<h1 class="title">${escapeHtml(title)}</h1>` : ""}
      ${description ? `<p class="desc">${escapeHtml(description)}</p>` : ""}
      ${
        tags.length > 0
          ? `<div class="tags">${tags
              .map((t) => `<span class="tag">#${escapeHtml(t)}</span>`)
              .join("")}</div>`
          : ""
      }
      <div class="author-row">
        ${
          safeAvatarUrl
            ? `<img src="${safeAvatarUrl}" class="avatar" alt="${escapeHtml(authorName)}">`
            : `<div class="avatar">${escapeHtml(authorName.charAt(0).toUpperCase())}</div>`
        }
        <div style="font-weight: 600; font-size: 0.92rem;">${escapeHtml(authorName)}</div>
      </div>
      <div class="actions-bar">
        <a href="${safeDeepLink}" class="btn-open" style="flex: 1;">Open in Pinberry</a>
        <button class="btn-action" onclick="navigator.clipboard?.writeText(window.location.href)">Copy link</button>
      </div>
    </div>
  </main>
</body>
</html>`;
}

function renderAlbumWebFallbackHtml({
  title,
  description,
  authorName,
  pins,
  appDeepLink,
  origin,
}) {
  const safeDeepLink = escapeHtml(appDeepLink);
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>${escapeHtml(title)} - Pinberry</title>
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
  <meta property="og:site_name" content="Pinberry">
  <meta property="og:title" content="${escapeHtml(title)}">
  <meta property="og:description" content="${escapeHtml(description)}">
  <style>
    :root { --bg: #0C0D10; --card-bg: #181A20; --text-main: #F1F3F7; --text-muted: #9BA2B0; --primary: #E60023; }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { background: var(--bg); color: var(--text-main); font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; min-height: 100vh; }
    header { display: flex; align-items: center; justify-content: space-between; padding: 12px 20px; background: rgba(19,21,26,0.85); backdrop-filter: blur(12px); position: sticky; top: 0; }
    .brand { color: var(--text-main); text-decoration: none; font-weight: 600; }
    .btn-open { background: var(--primary); color: #fff; text-decoration: none; padding: 8px 16px; border-radius: 999px; font-size: 0.88rem; font-weight: 600; }
    main { max-width: 960px; margin: 20px auto; padding: 0 16px 40px; display: flex; flex-direction: column; gap: 20px; }
    .album-header { background: var(--card-bg); border-radius: 16px; padding: 20px; display: flex; flex-direction: column; gap: 8px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(180px, 1fr)); gap: 10px; }
    @media (max-width: 600px) { .grid { grid-template-columns: repeat(2, 1fr); gap: 8px; } }
    .pin-card { background: var(--card-bg); border-radius: 10px; overflow: hidden; text-decoration: none; color: inherit; display: flex; flex-direction: column; }
    .pin-card img { width: 100%; aspect-ratio: 1; object-fit: cover; display: block; }
    .pin-card-info { padding: 8px 10px; font-size: 0.85rem; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  </style>
</head>
<body>
  <header>
    <a href="/" class="brand">Pinberry</a>
    <a href="${safeDeepLink}" class="btn-open">Open in App</a>
  </header>
  <main>
    <div class="album-header">
      <div style="color: var(--text-muted); font-size: 0.82rem;">${pins.length} pins • ${escapeHtml(authorName)}</div>
      <h1 style="font-size: 1.45rem; font-weight: 600;">${escapeHtml(title)}</h1>
      ${description ? `<p style="color: var(--text-muted);">${escapeHtml(description)}</p>` : ""}
    </div>
    <div class="grid">
      ${pins
        .map((p) => {
          const thumb = p.photo
            ? `${origin}/i/${encodeURIComponent(p.id)}/${encodeURIComponent(p.photo)}`
            : "";
          const pTitle = p.title || "Untitled Pin";
          return `<a href="/p/${encodeURIComponent(p.id)}" class="pin-card">
            ${
              thumb
                ? `<img src="${escapeHtml(thumb)}" alt="${escapeHtml(pTitle)}" loading="lazy">`
                : `<div style="aspect-ratio: 1; background: #21242D;"></div>`
            }
            <div class="pin-card-info">${escapeHtml(pTitle)}</div>
          </a>`;
        })
        .join("")}
    </div>
  </main>
</body>
</html>`;
}

function renderNotFoundHtml(title, message) {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>${escapeHtml(title)} - Pinberry</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    body { background: #0C0D10; color: #F1F3F7; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; min-height: 100vh; display: flex; align-items: center; justify-content: center; text-align: center; padding: 20px; }
    .card { background: #181A20; border-radius: 16px; padding: 32px 24px; max-width: 420px; width: 100%; }
    h1 { font-size: 1.4rem; margin-bottom: 10px; font-weight: 600; }
    p { color: #9BA2B0; margin-bottom: 20px; line-height: 1.5; }
    a { background: #E60023; color: #fff; text-decoration: none; padding: 10px 20px; border-radius: 999px; font-weight: 600; display: inline-block; }
  </style>
</head>
<body>
  <div class="card">
    <h1>${escapeHtml(title)}</h1>
    <p>${escapeHtml(message)}</p>
    <a href="/">Go to Pinberry</a>
  </div>
</body>
</html>`;
}
