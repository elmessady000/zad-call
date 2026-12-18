import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/circle.dart';

/// تخزين الدوائر على الجهاز.
/// ملاحظة أمنية: SharedPreferences خاص بالتطبيق ومش مقروء لتطبيقات تانية على جهاز
/// غير مُخترق. لو عايزين طبقة أقوى: flutter_secure_storage (Keystore)، وده إضافة
/// حزمة جديدة محتاجة تجربة بناء.
class CircleStore {
  static const String _key = 'circles_v1';

  static Future<List<Circle>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Circle.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<Circle> circles) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(circles.map((c) => c.toJson()).toList()));
  }

  static Future<List<Circle>> upsert(Circle circle) async {
    final circles = await load();
    final index = circles.indexWhere((c) => c.id == circle.id);
    if (index >= 0) {
      circles[index] = circle;
    } else {
      circles.add(circle);
    }
    await save(circles);
    return circles;
  }

  static Future<List<Circle>> remove(String id) async {
    final circles = await load();
    circles.removeWhere((c) => c.id == id);
    await save(circles);
    return circles;
  }

  /// إنشاء دايرة جديدة بمفاتيح عشوائية على الجهاز.
  static Circle create(String name) {
    final random = Random.secure();
    final idBytes = List<int>.generate(9, (_) => random.nextInt(256));
    return Circle(
      id: _b64(idBytes),
      name: name,
      authKey: _b64(List<int>.generate(32, (_) => random.nextInt(256))),
      e2eeKey: _b64(List<int>.generate(32, (_) => random.nextInt(256))),
    );
  }

  static String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
}
