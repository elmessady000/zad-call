class AppConfig {
  // ===== LiveKit project =====
  static const String livekitUrl = 'wss://khair-zad-ve82gk5n.livekit.cloud';

  // ===== سيرفر التوكن (Cloudflare Worker) =====
  // التطبيق مابيوقّعش توكنات ومابيشيلش API Secret ومفيش سر مشترك عام.
  // كل دايرة ليها مفتاحها، والسيرفر بيتأكد إن الطالب عضو قبل ما يدّيه توكن.
  // انشر الـWorker (شوف server/README-ar.md) وحط الرابط هنا.
  static const String workerBaseUrl = 'https://YOUR_WORKER_SUBDOMAIN.workers.dev';
  static const String tokenServerUrl = '$workerBaseUrl/token';
  static const String circleServerUrl = '$workerBaseUrl/circle';
}
