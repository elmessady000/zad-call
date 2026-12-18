import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/circle.dart';

/// شاشة الـQR:
/// - لو جالها دايرة: تعرض رمزها (اللي فيه المعرّف والمفاتيح) + تاب لمسح رمز حد تاني.
/// - لو من غير دايرة: مسح بس، للانضمام لدايرة موجودة.
class QrScreen extends StatelessWidget {
  final Circle? circle;
  const QrScreen({super.key, this.circle});

  @override
  Widget build(BuildContext context) {
    final myQr = circle?.toQrPayload();

    if (myQr == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('الانضمام لدايرة'),
          backgroundColor: const Color(0xFF0F766E),
          foregroundColor: Colors.white,
        ),
        body: _ScannerView(),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('دايرة ${circle!.name}'),
          backgroundColor: const Color(0xFF0F766E),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.qr_code), text: 'رمز الدايرة'),
              Tab(icon: Icon(Icons.qr_code_scanner), text: 'مسح رمز قريب'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text(
                    'اطلب من القريب مسح الرمز ده بكاميرا التطبيق عشان يدخل الدايرة',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
                    ),
                    child: QrImageView(
                      data: myQr,
                      version: QrVersions.auto,
                      size: 250.0,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('اسم الدايرة: ${circle!.name}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('معرّف الدايرة: ${circle!.id}',
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 12),
                  const Text(
                    'الرمز فيه مفتاح تشفير الدايرة. اللي يمسحه يبقى عضو فيها ويقدر يفك تشفير مكالماتها، '
                    'فمتمسحوش لغير الناس اللي عايزهم معاك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.orange, fontSize: 12),
                  ),
                ],
              ),
            ),
            _ScannerView(),
          ],
        ),
      ),
    );
  }
}

class _ScannerView extends StatefulWidget {
  @override
  State<_ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<_ScannerView> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MobileScanner(
          onDetect: (capture) {
            if (_handled) return;
            for (final barcode in capture.barcodes) {
              final raw = barcode.rawValue;
              if (raw == null) continue;
              final parsed = Circle.tryParseQr(raw);
              if (parsed != null) {
                _handled = true;
                Navigator.pop(context, parsed);
                return;
              }
            }
          },
        ),
        const Positioned(
          bottom: 24,
          left: 0,
          right: 0,
          child: Text(
            'وجّه الكاميرا على رمز الدايرة',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 15),
          ),
        ),
      ],
    );
  }
}
