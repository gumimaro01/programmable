import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/audio/sounds.dart';
import 'package:programmable/battle/attack_cue.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';
import 'package:programmable/ui/attack_fx.dart';

void main() {
  test('each ATK, SP and new MOD has a dedicated drawing and sound', () {
    final actions = BlockType.values.where(
      (b) => b.isAction || b.expansion || b.usesCombo,
    );
    expect(AttackCue.values.map((a) => a.chip), unorderedEquals(actions));
    expect(Sfx.attacks.keys, unorderedEquals(AttackCue.values));
    final samples = <int>{};
    for (final cue in AttackCue.values) {
      final data = sfxSamples(Sfx.attacks[cue]!);
      expect(samples.add(Object.hashAll(data)), isTrue, reason: cue.name);
      final fx = AttackFx(cue, 0);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      for (var i = 0; i <= 20; i++) {
        fx.paint(
          canvas,
          const Offset(35, 60),
          const Offset(205, 63),
          26,
          cue.seconds * i / 20,
        );
      }
      recorder.endRecording().dispose();
    }
  });

  test('an activation emits one cue, including DoT and loop replays', () {
    for (final chip in BlockType.values.where((b) => b.isAction)) {
      final engine = BattleEngine(
        hardware: Hardware(cpuSpeed: 1, ramGb: const [128], ssdBlocks: 10),
        files: [
          ProgramFile('fx.prg', [chip, BlockType.loop]),
        ],
      );
      final casts = <BlockType>[];
      engine.tick(1, onAction: casts.add);
      expect(casts, [chip, chip], reason: chip.name);
    }
  });
}
