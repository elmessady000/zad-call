// اختبار الـWorker محليًا على Node (من غير نشر).
// التشغيل:  LIVEKIT_API_SECRET=... LIVEKIT_API_KEY=... node test-worker.mjs
// بيشغّل worker.js الحقيقي بكود المشروع، ويتأكد إن العضو بيدخل وغير العضو بيترفض.
import worker from './worker.js';

const mem = new Map();
const KV = {
  async get(k) { return mem.has(k) ? mem.get(k) : null; },
  async put(k, v) { mem.set(k, v); },
};

const env = {
  LIVEKIT_API_KEY: process.env.LIVEKIT_API_KEY || '',
  LIVEKIT_API_SECRET: process.env.LIVEKIT_API_SECRET || '',
  LIVEKIT_URL: process.env.LIVEKIT_URL || 'wss://khair-zad-ve82gk5n.livekit.cloud',
  TOKEN_TTL_SECONDS: '600',
  CIRCLES: KV,
};

const enc = new TextEncoder();
const b64 = (b) => Buffer.from(b).toString('base64url');
async function hmac(keyStr, msg) {
  const k = await crypto.subtle.importKey('raw', enc.encode(keyStr), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return b64(new Uint8Array(await crypto.subtle.sign('HMAC', k, enc.encode(msg))));
}
const post = (path, body) => worker.fetch(new Request('https://w' + path, {
  method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
}), env);

const circleId = 'zadtest' + Math.random().toString(36).slice(2, 8);
const memberKey = b64(crypto.getRandomValues(new Uint8Array(32)));
const outsiderKey = b64(crypto.getRandomValues(new Uint8Array(32)));
const identity = 'member-01';

let pass = 0, fail = 0;
function check(label, got, want) {
  const ok = got === want;
  ok ? pass++ : fail++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${label}: got ${got}, want ${want}`);
}

// 1) إنشاء الدايرة
let r = await post('/circle', { circleId, authKey: memberKey, circleName: 'دايرة الاختبار' });
check('create circle', r.status, 201);

// 2) محاولة اختطاف الدايرة بمفتاح تاني
r = await post('/circle', { circleId, authKey: outsiderKey, circleName: 'hijack' });
check('hijack register blocked', r.status, 409);

// 3) عضو حقيقي → 200
const ts = Math.floor(Date.now() / 1000);
const nonce = b64(crypto.getRandomValues(new Uint8Array(12)));
let proof = await hmac(memberKey, `${circleId}|${identity}|${ts}|${nonce}`);
r = await post('/token', { circleId, identity, name: 'عضو', ts, nonce, proof });
check('member gets token', r.status, 200);
const memberBody = await r.json();

// 4) غير عضو (معاه التطبيق بس، من غير مفتاح الدايرة) → 403
const ts2 = Math.floor(Date.now() / 1000);
const nonce2 = b64(crypto.getRandomValues(new Uint8Array(12)));
const badProof = await hmac(outsiderKey, `${circleId}|${identity}|${ts2}|${nonce2}`);
r = await post('/token', { circleId, identity: 'outsider-99', name: 'غريب', ts: ts2, nonce: nonce2, proof: badProof });
check('outsider rejected', r.status, 403);
const outsiderBody = await r.json();
console.log('       outsider body:', JSON.stringify(outsiderBody));

// 5) عضو بيحاول يدخل دايرة مش موجودة → 404
r = await post('/token', { circleId: 'nosuchcircle', identity, name: 'x', ts: ts2, nonce: nonce2, proof: badProof });
check('unknown circle', r.status, 404);

// 6) طلب قديم (replay) → 401
const oldTs = ts - 600;
const proofOld = await hmac(memberKey, `${circleId}|${identity}|${oldTs}|${nonce}`);
r = await post('/token', { circleId, identity, name: 'عضو', ts: oldTs, nonce, proof: proofOld });
check('stale request rejected', r.status, 401);

// 7) التوكن اللي العضو أخده فعلاً صالح عند LiveKit؟
if (memberBody.token) {
  const res = await fetch('https://khair-zad-ve82gk5n.livekit.cloud/rtc/validate', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + memberBody.token, 'Content-Type': 'application/json' },
    body: '{}',
  });
  const txt = await res.text();
  check('LiveKit accepts member token', res.status, 200);
  console.log('       LiveKit said:', txt.slice(0, 60), '| room:', memberBody.room);
}

console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail === 0 ? 0 : 1);
