import 'package:flutter/material.dart';

import 'ui/setup_screen.dart';

void main() => runApp(const ProgrammableApp());

class ProgrammableApp extends StatelessWidget {
  const ProgrammableApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PROGRAMMABLE',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.black,
          brightness: Brightness.light,
        ).copyWith(primary: const Color(0xFF222222)),
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'monospace',
        useMaterial3: true,
      ),
      home: const SetupScreen(),
    );
  }
}
