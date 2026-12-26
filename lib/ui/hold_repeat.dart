import 'dart:async';

import 'package:flutter/material.dart';

import '../audio/sound.dart';

/// A − or + button: one step per tap, and step after step while it is held
/// down. Takes the tap even when there is no step left ([onStep] is null).
class HoldRepeat extends StatefulWidget {
  const HoldRepeat({super.key, required this.onStep, required this.child});
  final VoidCallback? onStep;
  final Widget child;

  @override
  State<HoldRepeat> createState() => _HoldRepeatState();
}

class _HoldRepeatState extends State<HoldRepeat> {
  static const _every = Duration(milliseconds: 80);
  Timer? _timer;

  void _step() {
    final step = widget.onStep;
    if (step == null) {
      _stop();
      return;
    }
    Sound.fx(Sfx.toggle);
    step();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _step,
    onLongPressStart: (_) {
      _step();
      _timer = Timer.periodic(_every, (_) => _step());
    },
    onLongPressEnd: (_) => _stop(),
    onLongPressCancel: _stop,
    child: widget.child,
  );
}
