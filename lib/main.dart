import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/control_settings.dart';
import 'screens/page_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  await ControlSettings.instance.load();
  runApp(const Nes300App());
}

class Nes300App extends StatelessWidget {
  const Nes300App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NES300',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935),
          brightness: Brightness.dark,
        ),
      ),
      home: const PageScreen(page: 1),
    );
  }
}
