import 'dart:convert';

/// دايرة: مجموعة مغلقة ليها معرّف ومفتاحين.
/// - authKey: بيثبت للـWorker إنك عضو (بيتبعت كـHMAC proof، مش كقيمة خام).
/// - e2eeKey: مفتاح تشفير الميديا للدايرة.
/// المفتاحان بيتولدوا عشوائي على الجهاز أول مرة، وبيتوزعوا مع الـQR.
class Circle {
  final String id;
  final String name;
  final String authKey;
  final String e2eeKey;

  const Circle({
    required this.id,
    required this.name,
    required this.authKey,
    required this.e2eeKey,
  });

  /// الغرفة اللي السيرفر بيحددها للدايرة (السيرفر هو اللي بيقرر، مش العميل).
  String get roomName => 'zad_circle_$id';

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'authKey': authKey,
        'e2eeKey': e2eeKey,
      };

  factory Circle.fromJson(Map<String, dynamic> json) => Circle(
        id: json['id'] as String,
        name: json['name'] as String,
        authKey: json['authKey'] as String,
        e2eeKey: json['e2eeKey'] as String,
      );

  /// صيغة الـQR: بادئة إصدار + base64 لـJSON.
  String toQrPayload() =>
      'zad1:${base64Url.encode(utf8.encode(jsonEncode(toJson())))}';

  static Circle? tryParseQr(String raw) {
    try {
      if (!raw.startsWith('zad1:')) return null;
      final decoded =
          utf8.decode(base64Url.decode(base64Url.normalize(raw.substring(5))));
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      if (map['id'] is! String ||
          map['authKey'] is! String ||
          map['e2eeKey'] is! String) {
        return null;
      }
      return Circle.fromJson({
        'id': map['id'],
        'name': (map['name'] as String?) ?? 'دايرة',
        'authKey': map['authKey'],
        'e2eeKey': map['e2eeKey'],
      });
    } catch (_) {
      return null;
    }
  }
}
