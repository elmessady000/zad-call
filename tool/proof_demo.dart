// ignore_for_file: avoid_print
// أداة تطوير: بتطلع نفس الـproof اللي TokenService بيبعته للـWorker.
// الهدف: نتأكد إن كود العميل وكود السيرفر بيتفقوا على نفس الصيغة.
// التشغيل: dart run tool/proof_demo.dart <circleId> <authKey> <identity>
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

void main(List<String> args) {
  final circleId = args[0];
  final authKey = args[1];
  final identity = args[2];

  final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final random = Random.secure();
  final nonce = base64Url
      .encode(List<int>.generate(12, (_) => random.nextInt(256)))
      .replaceAll('=', '');
  final message = '$circleId|$identity|$ts|$nonce';
  final proof = base64Url
      .encode(Hmac(sha256, utf8.encode(authKey)).convert(utf8.encode(message)).bytes)
      .replaceAll('=', '');

  print(jsonEncode({
    'circleId': circleId,
    'identity': identity,
    'name': 'عضو من التطبيق',
    'ts': ts,
    'nonce': nonce,
    'proof': proof,
  }));
}
