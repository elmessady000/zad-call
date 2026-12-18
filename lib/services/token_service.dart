import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/circle.dart';

class TokenResult {
  final String token;
  final String room;
  const TokenResult({required this.token, required this.room});
}

/// بيجيب توكن LiveKit من سيرفر التوكن.
/// مفيش API Secret في التطبيق، ومفيش سر مشترك عام:
/// كل طلب لازم يثبت إن صاحبه عضو في الدايرة عن طريق HMAC بمفتاح الدايرة.
class TokenService {
  static Future<TokenResult> fetchToken({
    required Circle circle,
    required String participantId,
    required String participantName,
  }) async {
    final result = await _request(circle, participantId, participantName);
    if (result.statusCode == 404) {
      // الدايرة لسه مش متسجلة على السيرفر (مثلاً اتعملت أوفلاين) — نسجلها ونجرب مرة.
      await _register(circle);
      final retry = await _request(circle, participantId, participantName);
      return _parse(retry);
    }
    return _parse(result);
  }

  static Future<http.Response> _request(
    Circle circle,
    String participantId,
    String participantName,
  ) async {
    final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final random = Random.secure();
    final nonce = base64Url
        .encode(List<int>.generate(12, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    final message = '${circle.id}|$participantId|$ts|$nonce';
    final proof = base64Url
        .encode(Hmac(sha256, utf8.encode(circle.authKey))
            .convert(utf8.encode(message))
            .bytes)
        .replaceAll('=', '');

    return http
        .post(
          Uri.parse(AppConfig.tokenServerUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'circleId': circle.id,
            'identity': participantId,
            'name': participantName,
            'ts': ts,
            'nonce': nonce,
            'proof': proof,
          }),
        )
        .timeout(const Duration(seconds: 15));
  }

  static Future<void> _register(Circle circle) async {
    await http
        .post(
          Uri.parse(AppConfig.circleServerUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'circleId': circle.id,
            'authKey': circle.authKey,
            'circleName': circle.name,
          }),
        )
        .timeout(const Duration(seconds: 15));
  }

  static TokenResult _parse(http.Response response) {
    if (response.statusCode == 403) {
      throw Exception('not_a_member');
    }
    if (response.statusCode != 200) {
      throw Exception('token server error ${response.statusCode}');
    }
    final data = jsonDecode(response.body);
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw Exception('token server returned no token');
    }
    return TokenResult(token: token, room: (data['room'] as String?) ?? '');
  }
}
