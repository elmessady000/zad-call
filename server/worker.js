// ZAD token server (Cloudflare Worker)
//
// بيصدر توكنات LiveKit قصيرة الأجل بعد ما يتأكد إن الطالب عضو فعلاً في الدايرة.
// السر بتاع LiveKit مش موجود في التطبيق، ومفيش "سر مشترك عام" — كل دايرة ليها مفتاحها.
//
// التدفق:
//   1. أول واحد بيعمل دايرة: POST /circle  {circleId, authKey}
//   2. أي عضو عنده authKey: POST /token  {circleId, identity, name, ts, nonce, proof}
//      proof = base64url(HMAC-SHA256(authKey, "circleId|identity|ts|nonce"))
//   3. غير العضو (مفيش عنده authKey) مش يقدر يعمل proof صالح → 403
//
// التخزين: KV binding اسمه CIRCLES (مجاني).

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
  'Access-Control-Max-Age': '86400',
};

const MAX_CLOCK_SKEW_SECONDS = 120;

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', ...CORS },
  });
}

function b64url(bytes) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function b64urlStr(str) {
  return b64url(new TextEncoder().encode(str));
}

async function hmacB64(keyStr, message) {
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(keyStr),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(message));
  return b64url(new Uint8Array(sig));
}

async function signJwt(payload, apiSecret) {
  const body = b64urlStr(JSON.stringify({ alg: 'HS256', typ: 'JWT' })) + '.' + b64urlStr(JSON.stringify(payload));
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(apiSecret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(body));
  return body + '.' + b64url(new Uint8Array(sig));
}

function safeEqual(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

// أسماء مسموح بها: حروف عربي/إنجليزي، أرقام، _ - . : ومسافة. ممنوع أي حاجة تانية.
function clean(value, maxLen) {
  if (typeof value !== 'string') return '';
  const v = value.trim();
  if (!v || v.length > maxLen) return '';
  if (!/^[\p{L}\p{N}_.:@\- ]+$/u.test(v)) return '';
  return v;
}

function validCircleId(value) {
  return typeof value === 'string' && /^[A-Za-z0-9_-]{6,64}$/.test(value);
}

// الغرفة بتتحدد من السيرفر — العميل مش بيقدر يطلب أي غرفة عايزها.
function roomForCircle(circleId) {
  return 'zad_circle_' + circleId;
}

async function readJson(request) {
  try {
    return await request.json();
  } catch {
    return null;
  }
}

async function handleRegister(request, env) {
  const body = await readJson(request);
  if (!body) return json({ error: 'bad_json' }, 400);

  const circleId = body.circleId;
  const authKey = body.authKey;
  const name = clean(body.circleName, 64) || circleId;

  if (!validCircleId(circleId)) return json({ error: 'invalid_circle_id' }, 400);
  if (typeof authKey !== 'string' || authKey.length < 32 || authKey.length > 128) {
    return json({ error: 'invalid_auth_key' }, 400);
  }
  if (!env.CIRCLES) return json({ error: 'server_not_configured' }, 500);

  const key = 'circle:' + circleId;
  const existing = await env.CIRCLES.get(key);

  if (existing) {
    // الدايرة موجودة: التعديل مسموح بس للي معاه المفتاح الحالي.
    const current = JSON.parse(existing);
    if (!safeEqual(current.authKey, authKey)) {
      return json({ error: 'circle_exists' }, 409);
    }
    return json({ ok: true, circleId, room: roomForCircle(circleId), existed: true });
  }

  await env.CIRCLES.put(
    key,
    JSON.stringify({ authKey, name, createdAt: new Date().toISOString() }),
  );
  return json({ ok: true, circleId, room: roomForCircle(circleId), existed: false }, 201);
}

async function handleToken(request, env) {
  const body = await readJson(request);
  if (!body) return json({ error: 'bad_json' }, 400);

  const circleId = body.circleId;
  const identity = clean(body.identity, 64);
  const name = clean(body.name, 64) || identity;
  const ts = Number(body.ts);
  const nonce = typeof body.nonce === 'string' ? body.nonce : '';
  const proof = typeof body.proof === 'string' ? body.proof : '';

  if (!validCircleId(circleId)) return json({ error: 'invalid_circle_id' }, 400);
  if (!identity) return json({ error: 'invalid_identity' }, 400);
  if (!Number.isFinite(ts) || !nonce || nonce.length < 8 || nonce.length > 64) {
    return json({ error: 'invalid_request' }, 400);
  }

  const nowSec = Math.floor(Date.now() / 1000);
  if (Math.abs(nowSec - ts) > MAX_CLOCK_SKEW_SECONDS) {
    return json({ error: 'stale_request' }, 401);
  }

  if (!env.CIRCLES) return json({ error: 'server_not_configured' }, 500);
  const stored = await env.CIRCLES.get('circle:' + circleId);
  if (!stored) return json({ error: 'unknown_circle' }, 404);

  const circle = JSON.parse(stored);
  const expected = await hmacB64(circle.authKey, `${circleId}|${identity}|${ts}|${nonce}`);
  if (!safeEqual(proof, expected)) {
    // مش عضو: مفيش مفتاح الدايرة، فمش يقدر يعمل proof صالح.
    return json({ error: 'not_a_member' }, 403);
  }

  if (!env.LIVEKIT_API_KEY || !env.LIVEKIT_API_SECRET) {
    return json({ error: 'server_not_configured' }, 500);
  }

  const ttl = Math.min(Math.max(Number(env.TOKEN_TTL_SECONDS || 600), 60), 3600);
  const room = roomForCircle(circleId);
  const payload = {
    exp: nowSec + ttl,
    nbf: nowSec - 5,
    iat: nowSec,
    iss: env.LIVEKIT_API_KEY,
    sub: identity,
    name,
    video: {
      room,
      roomJoin: true,
      canPublish: true,
      canSubscribe: true,
      canPublishData: true,
    },
  };

  const token = await signJwt(payload, env.LIVEKIT_API_SECRET);
  return json({ token, url: env.LIVEKIT_URL || null, room, expiresIn: ttl });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    if (request.method === 'GET' && url.pathname === '/health') return json({ ok: true });

    if (request.method !== 'POST') return json({ error: 'not_found' }, 404);

    if (url.pathname === '/circle') return handleRegister(request, env);
    if (url.pathname === '/token') return handleToken(request, env);

    return json({ error: 'not_found' }, 404);
  },
};
