import 'package:flutter_test/flutter_test.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/game/catalog.dart';
import 'package:programmable/game/game_state.dart';
import 'package:programmable/game/parts.dart';

void main() {
  test('every block has a clear GB cost in 0.5GB steps', () {
    for (final b in BlockType.values) {
      expect(b.costGb, greaterThan(0), reason: b.label);
      expect((b.costGb * 2) % 1, 0, reason: b.label);
    }
  });

  test('attack and special blocks deal damage and never change speed', () {
    for (final b in BlockType.values.where((b) => b.isAction)) {
      expect(b.power, greaterThan(0), reason: b.label);
      expect(b.speedBonus, 0, reason: b.label);
      expect(b.powerBonus, 0, reason: b.label);
    }
  });

  test('MOD blocks deal no damage themselves', () {
    for (final b in BlockType.values.where((b) => !b.isAction)) {
      expect(b.power, 0, reason: b.label);
    }
  });

  test('labels are unique', () {
    final labels = {for (final b in BlockType.values) b.label};
    expect(labels.length, BlockType.values.length);
  });

  test('data mining uses only public tiers', () {
    expect(GameState.effectiveRates.keys.toSet(), Rarity.publicTiers.toSet());
  });

  test('the lineup has 117 blocks', () {
    expect(BlockType.archive.length, 117);
  });

  test('every block costs at most 6GB', () {
    for (final b in BlockType.values) {
      expect(b.costGb, lessThanOrEqualTo(6), reason: b.label);
    }
  });

  test('10 models of each kind, and 5 more with the new stock', () {
    int count(PartKind k, bool expansion) =>
        shopParts.where((p) => p.kind == k && p.expansion == expansion).length;
    for (final k in PartKind.values) {
      expect(count(k, false), k == PartKind.gpu ? 0 : 10, reason: k.label);
      expect(count(k, true), k == PartKind.cpu ? 0 : 5, reason: k.label);
    }
  });

  test('every shop part id is unique', () {
    final ids = [for (final p in shopParts) p.id];
    expect(ids.toSet().length, ids.length);
  });

  test('every MOD that boosts the next attack says that it stacks', () {
    for (final b in BlockType.values) {
      if (b.isAction) continue;
      for (final level in [0, 3]) {
        final text = blockDescription(b, level);
        expect(b.stacks, text.startsWith('次の「攻撃」「特殊」チップの'), reason: b.label);
        expect(b.stacks, text.contains('重ねがけ可'), reason: b.label);
      }
    }
  });
}
