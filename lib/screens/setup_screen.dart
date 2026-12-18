import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../services/circle_store.dart';
import 'home_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _circleController =
      TextEditingController(text: 'دائرة العيلة');
  bool _saving = false;

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final circleName = _circleController.text.trim();
    if (name.isEmpty || circleName.isEmpty) return;

    setState(() => _saving = true);

    final prefs = await SharedPreferences.getInstance();
    final String uniqueId = const Uuid().v4().substring(0, 8);

    await prefs.setString('user_name', name);
    await prefs.setString('user_id', uniqueId);
    await prefs.setBool('data_saver', false);

    // كل دايرة بتاخد مفاتيحها العشوائية على الجهاز، وبتتوزع بعد كده بالـQR.
    final circle = CircleStore.create(circleName);
    await CircleStore.upsert(circle);

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              const Icon(Icons.verified_user_rounded, size: 85, color: Color(0xFF0F766E)),
              const SizedBox(height: 16),
              const Text(
                'تطبيق ZAD للاتصال الآمن',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'خصوصية مطلقة بدون رقم هاتف • تشفير شامل E2EE • توفير ذكي للإنترنت',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'اسمك (مثال: أحمد، أمي، أبي)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _circleController,
                decoration: InputDecoration(
                  labelText: 'اسم أول دايرة',
                  helperText: 'تقدر تعمل دوائر تانية بعد كده: العيلة، الأصحاب، أي مجموعة',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.groups),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _saving ? null : _saveProfile,
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('دخول آمن الآن',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
