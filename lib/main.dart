import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/circle.dart';
import 'screens/setup_screen.dart';
import 'screens/home_screen.dart';
import 'services/circle_store.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final String? userName = prefs.getString('user_name');
  final String? userId = prefs.getString('user_id');
  final List<Circle> circles = await CircleStore.load();

  runApp(ZadApp(
    isRegistered: userName != null && userId != null && circles.isNotEmpty,
  ));
}

class ZadApp extends StatelessWidget {
  final bool isRegistered;
  const ZadApp({super.key, required this.isRegistered});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZAD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        );
      },
      home: isRegistered ? const HomeScreen() : const SetupScreen(),
    );
  }
}
