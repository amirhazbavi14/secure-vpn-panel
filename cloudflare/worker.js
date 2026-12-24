// Secure VPN Panel — subscription link Worker (Cloudflare Workers)
//
// Serves one subscription per secret token:
//
//   GET https://sub.example.com/sub/<token>
//   GET https://sub.example.com/sub/<token>?format=clash
//   GET https://sub.example.com/sub/<token>?format=singbox
//   GET https://sub.example.com/sub/<token>?format=plain   (default)
//
// Data source, in order:
//   1. KV namespace bound as `SUBS` — key is the token, value is either
//      a JSON object:
//        {
//          "body":        "<base64 or plain list of vless:// vmess:// ... links>",
//          "bodyClash":   "<optional Clash/Mihomo YAML variant>",
//          "bodySingbox": "<optional sing-box JSON variant>",
//          "upload":      0,            // bytes used uploading   (optional)
//          "download":    0,            // bytes used downloading (optional)
//          "total":       0,            // byte quota, 0 = unlimited (optional)
//          "expire":      0,            // Unix seconds, 0 = never expires (optional)
//          "filename":    "my-sub.txt", // optional download file name
//          "title":       "My VPN"      // optional profile title
//        }
//      or a plain-text body (used as-is, no usage metadata).
//   2. Environment fallback for a single subscription (no KV needed):
//        SUB_TOKEN / SUB_BODY            (required pair)
//        SUB_BODY_CLASH / SUB_BODY_SINGBOX   (optional variants)
//        SUB_UPLOAD / SUB_DOWNLOAD / SUB_TOTAL / SUB_EXPIRE (optional)
//        SUB_FILENAME / SUB_TITLE        (optional)
//      Set these with `wrangler secret put`, never commit real values.
//
// Unknown tokens get a bare 404. Nothing here contains a real secret;
// see cloudflare/README.md and docs/domain-cloudflare.md.

const DEFAULT_TITLE = "Secure VPN Panel";
const FORMATS = new Set(["plain", "clash", "singbox"]);
const MAX_TOKEN_LENGTH = 512;

// Constant-time-ish string comparison: always scans the full length of
// the longer input so the response time does not reveal how many leading
// characters of a guessed token were correct.
function timingSafeEqual(a, b) {
  const len = Math.max(a.length, b.length);
  let diff = a.length ^ b.length;
  for (let i = 0; i < len; i++) {
    const ca = i < a.length ? a.charCodeAt(i) : 0;
    const cb = i < b.length ? b.charCodeAt(i) : 0;
    diff |= ca ^ cb;
  }
  return diff === 0;
}

function toNonNegativeInt(value) {
  const n = Number(value);
  if (!Number.isFinite(n) || n <= 0) return 0;
  return Math.floor(n);
}

// Keep only characters that are safe inside a quoted filename header.
function sanitizeFilename(name, fallback) {
  const cleaned = String(name || "")
    .replace(/[^A-Za-z0-9._-]+/g, "_")
    .replace(/^[._]+/, "")
    .slice(0, 100);
  return cleaned || fallback;
}

// Clients (v2rayNG, Streisand, Hiddify, Clash/Mihomo, sing-box, ...)
// accept `profile-title: base64:<utf8-base64>`, which also carries
// non-ASCII titles safely in a header.
function profileTitleHeader(title) {
  const bytes = new TextEncoder().encode(String(title));
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return "base64:" + btoa(binary);
}

function notFound() {
  return new Response("Not Found\n", {
    status: 404,
    headers: {
      "content-type": "text/plain; charset=utf-8",
      "cache-control": "no-store",
    },
  });
}

// Normalise a KV value (JSON object or plain text) into a record.
function parseKvValue(raw) {
  if (raw == null) return null;
  const text = String(raw);
  const trimmed = text.trim();
  if (trimmed.startsWith("{")) {
    try {
      const obj = JSON.parse(trimmed);
      if (obj && typeof obj === "object" && typeof obj.body === "string") {
        return obj;
      }
      // JSON without a string body is a misconfiguration, not a body.
      return null;
    } catch {
      // Not valid JSON after all — fall through and serve it as plain text.
    }
  }
  return { body: text };
}

function recordFromEnv(env) {
  if (!env.SUB_BODY) return null;
  return {
    body: String(env.SUB_BODY),
    bodyClash: env.SUB_BODY_CLASH ? String(env.SUB_BODY_CLASH) : undefined,
    bodySingbox: env.SUB_BODY_SINGBOX ? String(env.SUB_BODY_SINGBOX) : undefined,
    upload: env.SUB_UPLOAD,
    download: env.SUB_DOWNLOAD,
    total: env.SUB_TOTAL,
    expire: env.SUB_EXPIRE,
    filename: env.SUB_FILENAME,
    title: env.SUB_TITLE,
  };
}

function subscriptionResponse(request, record, format) {
  let body = record.body;
  if (format === "clash" && typeof record.bodyClash === "string" && record.bodyClash) {
    body = record.bodyClash;
  } else if (
    format === "singbox" &&
    typeof record.bodySingbox === "string" &&
    record.bodySingbox
  ) {
    body = record.bodySingbox;
  }
  // If the requested variant is not stored, the plain body is served so
  // the link keeps working instead of erroring in the client app.

  const fallbackName =
    format === "clash"
      ? "subscription.yaml"
      : format === "singbox"
        ? "subscription.json"
        : "subscription.txt";
  const filename = sanitizeFilename(record.filename, fallbackName);

  const headers = {
    "content-type": "text/plain; charset=utf-8",
    "cache-control": "no-store",
    "content-disposition": `attachment; filename="${filename}"`,
    "profile-title": profileTitleHeader(record.title || DEFAULT_TITLE),
    // total=0 means unlimited and expire=0 means no expiry in the
    // de-facto subscription header convention used by client apps.
    "subscription-userinfo":
      `upload=${toNonNegativeInt(record.upload)}; ` +
      `download=${toNonNegativeInt(record.download)}; ` +
      `total=${toNonNegativeInt(record.total)}; ` +
      `expire=${toNonNegativeInt(record.expire)}`,
    // Ask clients to refresh the subscription every 24 hours.
    "profile-update-interval": "24",
  };

  return new Response(request.method === "HEAD" ? null : body, {
    status: 200,
    headers,
  });
}

export default {
  async fetch(request, env) {
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Method Not Allowed\n", {
        status: 405,
        headers: {
          allow: "GET, HEAD",
          "content-type": "text/plain; charset=utf-8",
          "cache-control": "no-store",
        },
      });
    }

    const url = new URL(request.url);
    const match = url.pathname.match(/^\/sub\/([^/]+)\/?$/);
    if (!match) return notFound();

    let token;
    try {
      token = decodeURIComponent(match[1]);
    } catch {
      return notFound();
    }
    if (!token || token.length > MAX_TOKEN_LENGTH) return notFound();

    const format = (url.searchParams.get("format") || "plain").toLowerCase();
    if (!FORMATS.has(format)) {
      return new Response("Unknown format. Use plain, clash or singbox.\n", {
        status: 400,
        headers: {
          "content-type": "text/plain; charset=utf-8",
          "cache-control": "no-store",
        },
      });
    }

    // 1) KV lookup: the token itself is the key, so an unknown token
    //    simply has no entry. KV keys are exact-match only.
    if (env.SUBS && typeof env.SUBS.get === "function") {
      let raw = null;
      try {
        raw = await env.SUBS.get(token);
      } catch {
        raw = null; // KV hiccup: fall through to the env fallback / 404.
      }
      const record = parseKvValue(raw);
      if (record) return subscriptionResponse(request, record, format);
    }

    // 2) Single-subscription environment fallback.
    if (env.SUB_TOKEN && timingSafeEqual(token, String(env.SUB_TOKEN))) {
      const record = recordFromEnv(env);
      if (record) return subscriptionResponse(request, record, format);
    }

    return notFound();
  },
};
