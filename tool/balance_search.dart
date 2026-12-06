// Searches for strong program files and loadouts, to retune the enemy HP
// curve (see test/floor_curve_test.dart) when blocks or parts change.
//
// Usage:
//   dart run tool/balance_search.dart files <ramGb> <ssdBlocks> [beamWidth]
//   dart run tool/balance_search.dart table
//
// Options (after the other arguments):
//   --max=<rarity>  only use blocks up to this rarity (c, uc, r, sr, ssr,
//                   lr, xr)
//   --level=<n>     every block is at fusion level +n (0-10)
//
// A file's score is the enemy HP it removes in [simSeconds] starting at
// [startFloor] on CPU 1.0x, with six RAM sticks all running that file (so
// blocks that scale with the number of files are counted fairly), divided
// by six. Files are built block by block with a beam search; a partial file
// is ranked by its best score after adding one more attack or special block.
import 'dart:io';
import 'dart:math' as math;

import 'package:programmable/battle/balance.dart';
import 'package:programmable/battle/battle_engine.dart';
import 'package:programmable/battle/blocks.dart';
import 'package:programmable/battle/hardware.dart';
import 'package:programmable/battle/program.dart';

const int startFloor = 951;
const double simSeconds = 12;
const int copies = 6;

/// Highest rarity used, and the fusion level of every block (see options).
Rarity maxRarity = Rarity.values.last;
int level = 0;

double score(List<BlockType> blocks, double ramGb, int ssd, {double cpu = 1}) {
  final file = ProgramFile(
    'f',
    blocks,
    levels: List.filled(blocks.length, level),
  );
  final e = BattleEngine(
    hardware: Hardware(
      cpuSpeed: cpu,
      ramGb: List.filled(copies, ramGb),
      ssdBlocks: ssd,
    ),
    files: List.filled(copies, file),
    startFloor: startFloor,
  );
  e.tick(simSeconds);
  var removed = 0;
  for (var f = startFloor; f < e.floor; f++) {
    removed += enemyHpForFloor(f);
  }
  removed += e.enemyMaxHp - e.enemyHp;
  return removed / copies;
}

double cost(List<BlockType> b) => b.fold(0.0, (s, x) => s + x.costGb);

class Found {
  Found(this.blocks, this.score);
  final List<BlockType> blocks;
  final double score;
  @override
  String toString() =>
      '${score.toStringAsFixed(0).padLeft(7)}  ${cost(blocks)}GB  '
      '${blocks.map((b) => b.name).join(', ')}';
}

List<Found> searchFiles(double ramGb, int ssd, {int width = 30}) {
  final all = BlockType.values
      .where((b) => b.costGb <= ramGb && b.rarity.index <= maxRarity.index)
      .toList();
  final actions = all.where((b) => b.isAction).toList();
  final best = <Found>[];
  void record(List<BlockType> b) {
    best.add(Found(b, score(b, ramGb, ssd)));
  }

  // Single blocks, and the actions worth trying as finishers.
  for (final a in all) {
    if (a.isAction) record([a]);
  }
  best.sort((a, b) => b.score.compareTo(a.score));
  final finishers = best.take(12).map((f) => f.blocks.first).toList();
  for (final a in actions) {
    if (!finishers.contains(a) &&
        (a.effect == BlockEffect.finale ||
            a.effect == BlockEffect.combo ||
            a.hits > 1)) {
      finishers.add(a);
    }
  }

  var beam = <List<BlockType>>[[]];
  for (var len = 1; len < ssd; len++) {
    final next = <(List<BlockType>, double)>[];
    final seen = <String>{};
    for (final prefix in beam) {
      for (final b in all) {
        final p = [...prefix, b];
        if (cost(p) > ramGb + 1e-9) continue;
        final key = p.map((x) => x.index).join(',');
        if (!seen.add(key)) continue;
        var s = p.any((x) => x.isAction) ? score(p, ramGb, ssd) : 0.0;
        if (s > 0) best.add(Found(p, s));
        for (final f in finishers) {
          final q = [...p, f];
          if (cost(q) > ramGb + 1e-9) continue;
          final qs = score(q, ramGb, ssd);
          if (qs > s) s = qs;
          best.add(Found(q, qs));
        }
        next.add((p, s));
      }
    }
    if (next.isEmpty) break;
    next.sort((a, b) => b.$2.compareTo(a.$2));
    beam = [for (final n in next.take(width)) n.$1];
    stderr.writeln('len $len: best ${next.first.$2.toStringAsFixed(0)}');
  }
  best.sort((a, b) => b.score.compareTo(a.score));
  final unique = <Found>[];
  final keys = <String>{};
  for (final f in best) {
    if (keys.add(f.blocks.map((x) => x.index).join(','))) unique.add(f);
    if (unique.length >= 10) break;
  }
  return unique;
}

void main(List<String> allArgs) {
  final args = <String>[];
  for (final a in allArgs) {
    if (a.startsWith('--max=')) {
      maxRarity = Rarity.values.byName(a.substring(6));
    } else if (a.startsWith('--level=')) {
      level = int.parse(a.substring(8));
    } else {
      args.add(a);
    }
  }
  if (args.isNotEmpty && args.first == 'files') {
    final gb = double.parse(args[1]);
    final ssd = int.parse(args[2]);
    final width = args.length > 3 ? int.parse(args[3]) : 30;
    final sw = Stopwatch()..start();
    for (final f in searchFiles(gb, ssd, width: width)) {
      stdout.writeln(f);
    }
    stderr.writeln('${sw.elapsed}');
    return;
  }
  if (args.isNotEmpty && args.first == 'table') {
    final ssds = [4, 6, 8, 10, 12, 16];
    for (final gb in [1.0, 2, 3, 4, 6, 8, 10, 12, 16, 24]) {
      final row = <String>[];
      for (final ssd in ssds) {
        final maxLen = math.min(ssd, (gb * 2).floor());
        if (ssd > ssds.first && maxLen < ssd && maxLen <= ssds.first) {
          row.add('-');
          continue;
        }
        final f = searchFiles(gb.toDouble(), ssd, width: 12).first;
        row.add(f.score.toStringAsFixed(0));
        stderr.writeln('$gb GB ssd $ssd: $f');
      }
      stdout.writeln('$gb\t${row.join('\t')}');
    }
    return;
  }
  stderr.writeln('see the comment at the top of this file');
  exit(64);
}
