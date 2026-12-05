import 'package:flutter/material.dart';

import 'data/control_settings.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ControlSettings.instance.load();
  runApp(const Game300App());
}

class Game300App extends StatelessWidget {
  const Game300App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '300 Games',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935),
          brightness: Brightness.dark,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
