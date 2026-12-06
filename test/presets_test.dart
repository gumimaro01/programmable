import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/presets.dart';

void main() {
  test('all presets fit the initial hardware', () {
    const hw = Hardware.initial;
    for (final p in presetPrograms) {
      expect(
        p.validate(ssdSlots: hw.ssdSlots, ramGb: hw.ramGb.first),
        isEmpty,
        reason: p.name,
      );
    }
  });
}
