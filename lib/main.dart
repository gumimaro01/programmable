import 'package:flutter/material.dart';

import 'game/game_state.dart';
import 'ui/home_shell.dart';

void main() => runApp(ProgrammableApp());

class ProgrammableApp extends StatelessWidget {
  ProgrammableApp({super.key, GameState? state}) : state = state ?? GameState();

  final GameState state;

  @override
  Widget build(BuildContext context) {
    return GameScope(
      state: state,
      child: MaterialApp(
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
        home: const HomeShell(),
      ),
    );
  }
}
