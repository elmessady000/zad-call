import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/circle.dart';
import '../services/circle_store.dart';
import 'call_screen.dart';
import 'qr_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _myName = '';
  String _myId = '';
  bool _dataSaver = false;
  List<Circle> _circles = [];

  @override
  void initState() {
    super.initState();
    _loadData();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await [Permission.camera, Permission.microphone].request();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final circles = await CircleStore.load();
    if (!mounted) return;
    setState(() {
      _myName = prefs.getString('user_name') ?? '';
      _myId = prefs.getString('user_id') ?? '';
      _dataSaver = prefs.getBool('data_saver') ?? false;
      _circles = circles;
    });
  }

  Future<void> _toggleDataSaver(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('data_saver', val);
    setState(() => _dataSaver = val);
  }

  Future<void> _createCircle() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('دايرة جديدة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'اسم الدايرة (العيلة، الأصحاب، أصحاب الولاد...)',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('إنشاء'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final circle = CircleStore.create(name);
    final circles = await CircleStore.upsert(circle);
    if (!mounted) return;
    setState(() => _circles = circles);
  }

  Future<void> _openQr([Circle? circle]) async {
    final joined = await Navigator.push<Circle>(
      context,
      MaterialPageRoute(builder: (_) => QrScreen(circle: circle)),
    );
    if (joined == null) return;
    final circles = await CircleStore.upsert(joined);
    if (!mounted) return;
    setState(() => _circles = circles);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم الانضمام لدايرة ${joined.name}')),
    );
  }

  Future<void> _deleteCircle(Circle circle) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف دايرة ${circle.name}؟'),
        content: const Text('هتخرج منها على الجهاز ده. الأعضاء التانيين مش هيتأثروا.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    final circles = await CircleStore.remove(circle.id);
    if (!mounted) return;
    setState(() => _circles = circles);
  }

  void _openCall(Circle circle, {required bool video}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CallScreen(
          circle: circle,
          myId: _myId,
          myName: _myName,
          peerName: circle.name,
          isVideo: video,
          dataSaver: _dataSaver,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ZAD - الدوائر',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
            Text('أهلاً $_myName • مشفر بالكامل',
                style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner, size: 28),
            tooltip: 'الانضمام لدايرة بـQR',
            onPressed: () => _openQr(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createCircle,
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('دايرة جديدة'),
      ),
      body: Column(
        children: [
          Container(
            color: _dataSaver ? Colors.amber.shade100 : Colors.teal.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Icon(
                  _dataSaver ? Icons.data_saver_on : Icons.speed,
                  color: _dataSaver ? Colors.orange.shade900 : const Color(0xFF0F766E),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _dataSaver
                        ? 'وضع توفير الباقة مُفعّل (استهلاك إنترنت منخفض جداً)'
                        : 'وضع الجودة الفائقة مُفعّل (صوت وصورة HD)',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                Switch(
                  value: _dataSaver,
                  activeColor: Colors.orange.shade800,
                  onChanged: _toggleDataSaver,
                ),
              ],
            ),
          ),
          Expanded(
            child: _circles.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'مفيش دوائر على الجهاز. اعمل دايرة جديدة، أو امسح رمز QR من حد عنده دايرة.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                    itemCount: _circles.length,
                    itemBuilder: (context, index) {
                      final circle = _circles[index];
                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const CircleAvatar(
                                    radius: 22,
                                    backgroundColor: Color(0xFF0F766E),
                                    foregroundColor: Colors.white,
                                    child: Icon(Icons.groups_rounded, size: 24),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(circle.name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold, fontSize: 17)),
                                        const Text('مشفرة بالكامل • لكل دايرة مفتاحها',
                                            style: TextStyle(fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.qr_code_2),
                                    tooltip: 'رمز الدايرة',
                                    onPressed: () => _openQr(circle),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    tooltip: 'حذف من جهازي',
                                    onPressed: () => _deleteCircle(circle),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0F766E),
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.videocam),
                                    label: const Text('فيديو'),
                                    onPressed: () => _openCall(circle, video: true),
                                  ),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF0F766E),
                                    ),
                                    icon: const Icon(Icons.call),
                                    label: const Text('صوت'),
                                    onPressed: () => _openCall(circle, video: false),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
