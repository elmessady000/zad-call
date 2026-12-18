# سيرفر التوكن (Cloudflare Worker) — المصادقة والتوكنات

## الفكرة
- التطبيق **مابيشيلش** API Secret، ومابيوقّعش توكنات بنفسه.
- مفيش «سر مشترك عام» جوه الـAPK. كل دايرة ليها مفتاحها الخاص.
- السيرفر مابيدّيش توكن غير لما يتأكد إن الطالب **عضو فعلاً في الدايرة المطلوبة**.
- السيرفر هو اللي بيحدد اسم الغرفة (`zad_circle_<id>`)، فالعميل مش يقدر يطلب أي غرفة.

## التدفق
1. **إنشاء دايرة** (أول عضو): التطبيق بيولّد `circleId` ومفتاحين عشوائيين على الجهاز:
   - `authKey` — يثبت العضوية.
   - `e2eeKey` — مفتاح تشفير الميديا (مش بيتبعت للسيرفر أبدًا).
   ثم: `POST /circle` بـ`{circleId, authKey, circleName}`.
2. **طلب توكن** (أي عضو): `POST /token` بـ
   ```json
   {"circleId":"...","identity":"...","name":"...","ts":1700000000,"nonce":"...","proof":"..."}
   ```
   حيث `proof = base64url(HMAC-SHA256(authKey, "circleId|identity|ts|nonce"))`.
3. السيرفر بيرفض:
   - `403 not_a_member` — الـproof غلط (مش عضو).
   - `401 stale_request` — الطلب قديم أكتر من دقيقتين (منع إعادة الإرسال).
   - `404 unknown_circle` — الدايرة مش متسجلة.
   - `409 circle_exists` — محاولة تغيير مفتاح دايرة موجودة من غير المفتاح الحالي.

## المطلوب من محمد (خطوات بأسماء الأزرار)
1. `dash.cloudflare.com` ← حساب مجاني (مفيش كارت).
2. **Workers & Pages** ← **Create** ← **Start with Hello World!** ← **Deploy**.
3. على الكمبيوتر: نزّل Node.js من `nodejs.org`، وافتح Terminal في مجلد `server`.
4. `npx wrangler login` ← **Allow** في المتصفح.
5. **اعمل مخزن الدوائر:**
   ```
   npx wrangler kv namespace create CIRCLES
   ```
   هيطبع `id = "..."` — حطه في `wrangler.toml` مكان `PUT_YOUR_KV_NAMESPACE_ID_HERE`.
6. الأسرار:
   ```
   npx wrangler secret put LIVEKIT_API_KEY
   npx wrangler secret put LIVEKIT_API_SECRET
   ```
7. `npx wrangler deploy`
8. هتاخد رابط زي `https://zad-token.<اسمك>.workers.dev` ← حطه في `lib/config.dart` في `workerBaseUrl`.

> مفيش `APP_SECRET` خلاص — اتشال لأنه كان «سر مشترك» جوه التطبيق، وده مش مصادقة.

## اختبار السيرفر محليًا (من غير نشر)
```
cd server
LIVEKIT_API_KEY=... LIVEKIT_API_SECRET=... node test-worker.mjs
```
بيغطي: إنشاء دايرة، منع الاختطاف، عضو → 200، غير عضو → 403، دايرة مجهولة → 404، طلب قديم → 401، والتوكن بيتقبل من LiveKit فعلاً.

## لو الـWorker وقع
- المكالمات الجديدة مش هتبدأ، والتطبيق بيقول «تعذر الاتصال» من غير كراش.
- المكالمة الشغالة مش هتتقطع (التوكن صالح 10 دقايق).
- الحل: Worker احتياطي في حساب تاني وحط رابطه كبديل، أو انقطاع قصير بيتحمل.

## حدود معروفة (لازم تتقال)
- **مفيش إلغاء عضوية**: اللي مسح الـQR يبقى عضو. لإخراج حد لازم تعمل دايرة بمفتاح جديد وتوزّع QR جديد.
- **الـ`authKey` بيتخزن على السيرفر** (مشفّر عند Cloudflare) عشان السيرفر يقدر يتحقق من الـproof.
- **التخزين على الجهاز**: `SharedPreferences` (خاص بالتطبيق، مش مقروء لتطبيقات تانية على جهاز غير مُخترق). لو عايزين أقوى: `flutter_secure_storage` وده محتاج تجربة بناء.
