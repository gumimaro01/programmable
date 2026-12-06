import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../battle/balance.dart';
import '../battle/blocks.dart';
import '../battle/hardware.dart';
import '../battle/program.dart';
import 'catalog.dart';
import 'parts.dart';

/// One owned copy of a code block (a card). Each copy can sit in at most
/// one file.
class OwnedBlock {
  OwnedBlock(this.id, this.type, {this.level = 0});
  final int id;
  final BlockType type;

  /// Fusion level (強化値), 0 to [maxBlockLevel].
  int level;

  bool get isMaxLevel => level >= maxBlockLevel;
}

/// A card kind: one block at one fusion level. Copies of the same block at
/// different levels are different cards.
typedef CardKind = ({BlockType type, int level});

/// A saved program file: an ordered list of owned block ids.
class SavedFile {
  SavedFile({required this.name, this.note = '', List<int>? blockIds})
    : blockIds = blockIds ?? [];

  String name;
  String note;
  final List<int> blockIds;
}

/// Gacha (データマイニング) prices. PLACEHOLDERS.
const int gachaSinglePrice = 500;
const int gachaTenPrice = 4500;

/// Drop rates per rarity for data mining. PLACEHOLDERS. Rarities with no
/// blocks yet are left out and the rest are re-weighted.
/// Weights add up to 1000 (C 50%, UC 25%, R 13%, SR 7%, SSR 3.5%, LR 1.2%,
/// XR 0.3%).
const gachaRates = <Rarity, int>{
  Rarity.c: 500,
  Rarity.uc: 250,
  Rarity.r: 130,
  Rarity.sr: 70,
  Rarity.ssr: 35,
  Rarity.lr: 12,
  Rarity.xr: 3,
};

/// Gold earned at the end of a run. PLACEHOLDER: 10G per floor reached.
int goldForFloor(int floor) => floor * 10;

/// Version of the save format written by [GameState.toJson]. Bump it when
/// the format changes and teach [GameState.restore] to read older versions.
const int saveVersion = 1;

/// Player progress shared by every tab. Saved on the device by
/// `GameAutosave` (see save_store.dart).
class GameState extends ChangeNotifier {
  GameState({
    this.gold = 3000,
    this.bestFloor = 0,
    Hardware? hardware,
    List<BlockType>? inventory,
    List<SavedFile>? files,
    math.Random? random,
  }) : _random = random ?? math.Random(),
       rig = hardware == null ? Rig() : Rig.fromHardware(hardware) {
    for (final t in inventory ?? _starterInventory) {
      _addOwned(t);
    }
    this.files.addAll(files ?? []);
    if (files == null) {
      final main = SavedFile(name: 'main.prg', note: 'メイン火力');
      this.files.add(main);
      for (final t in [
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.heavyAttack,
      ]) {
        addBlock(main, t);
      }
    }
    ramAssignment = List.filled(this.hardware.ramCount, null, growable: true);
    if (this.files.isNotEmpty) ramAssignment[0] = this.files.first;
  }

  /// PLACEHOLDER starter set.
  static const _starterInventory = [
    BlockType.normalAttack,
    BlockType.normalAttack,
    BlockType.normalAttack,
    BlockType.heavyAttack,
    BlockType.boost,
    BlockType.clockUp,
    BlockType.loop,
  ];

  final math.Random _random;
  int gold;
  int bestFloor;

  int _startFloor = 1;

  /// Floor the next dive starts from. Always one of [startFloorOptions].
  int get startFloor =>
      startFloorOptions.contains(_startFloor) ? _startFloor : 1;

  /// Floors the player can start a dive from, based on [bestFloor].
  List<int> get startFloorOptions => startFloorOptionsFor(bestFloor);

  /// Picks the start floor. Returns false if [floor] is not unlocked.
  bool setStartFloor(int floor) {
    if (!startFloorOptions.contains(floor)) return false;
    _startFloor = floor;
    notifyListeners();
    return true;
  }

  /// Owned and fitted hardware parts.
  final Rig rig;

  /// Hardware built from the fitted parts.
  Hardware get hardware => rig.hardware;
  int get hardCost => rig.hardCost;
  int get hardCostLimit => rig.board.costLimit;

  final List<OwnedBlock> inventory = [];
  final List<SavedFile> files = [];

  /// Which file each RAM stick runs (index = RAM slot).
  late List<SavedFile?> ramAssignment;

  int _nextId = 1;

  OwnedBlock _addOwned(BlockType t) {
    final b = OwnedBlock(_nextId++, t);
    inventory.add(b);
    return b;
  }

  OwnedBlock block(int id) => inventory.firstWhere((b) => b.id == id);

  /// Largest RAM stick; a file must fit it to run anywhere.
  double get maxRamGb => hardware.ramGb.reduce(math.max);

  // ---- program files ------------------------------------------------------

  /// The file that currently holds block [id], if any.
  SavedFile? fileUsing(int id) {
    for (final f in files) {
      if (f.blockIds.contains(id)) return f;
    }
    return null;
  }

  int ownedCount(BlockType t) => inventory.where((b) => b.type == t).length;

  /// Copies of [t] not placed in any file.
  int freeCount(BlockType t) =>
      inventory.where((b) => b.type == t && fileUsing(b.id) == null).length;

  ProgramFile toProgram(SavedFile f) => ProgramFile(
    f.name,
    [for (final id in f.blockIds) block(id).type],
    levels: [for (final id in f.blockIds) block(id).level],
  );

  /// Copies of [t], highest fusion level first.
  List<OwnedBlock> copiesOf(BlockType t) =>
      inventory.where((b) => b.type == t).toList()
        ..sort((a, b) => b.level.compareTo(a.level));

  /// Highest fusion level among the copies of [t] (0 if none).
  int bestLevel(BlockType t) => inventory
      .where((b) => b.type == t)
      .fold(0, (m, b) => math.max(m, b.level));

  // ---- cards (one per block and fusion level) --------------------------------

  /// Each block and fusion level that is owned counts as its own card:
  /// 重撃 +0 and 重撃 +3 are listed apart. Block order, then highest level
  /// first.
  List<CardKind> get cardKinds {
    final kinds = {for (final b in inventory) (type: b.type, level: b.level)};
    return kinds.toList()..sort((a, b) {
      final byType = a.type.index.compareTo(b.type.index);
      return byType != 0 ? byType : b.level.compareTo(a.level);
    });
  }

  /// Copies of [t] at fusion level [level].
  List<OwnedBlock> copiesAt(BlockType t, int level) => [
    for (final b in inventory)
      if (b.type == t && b.level == level) b,
  ];

  int ownedCountAt(BlockType t, int level) => copiesAt(t, level).length;

  /// Copies of [t] at [level] not placed in any file.
  int freeCountAt(BlockType t, int level) =>
      copiesAt(t, level).where((b) => fileUsing(b.id) == null).length;

  // ---- 強化合成 (fusion) -------------------------------------------------------

  /// The copy of [t] that fusion raises: the highest level one below
  /// [maxBlockLevel], or null.
  OwnedBlock? fusionTarget(BlockType t) {
    for (final b in copiesOf(t)) {
      if (!b.isMaxLevel) return b;
    }
    return null;
  }

  /// The copy of [t] that fusion uses up: a lowest-level copy that is not
  /// [target], not in a file and not above [target]'s level, or null.
  OwnedBlock? fusionMaterial(BlockType t, OwnedBlock target) {
    final spares = copiesOf(t).reversed.where(
      (b) => b != target && fileUsing(b.id) == null && b.level <= target.level,
    );
    return spares.isEmpty ? null : spares.first;
  }

  /// Why [target] cannot be fused with [material], or null if it can.
  String? fuseError(OwnedBlock target, OwnedBlock? material) {
    if (target.isMaxLevel) return '最大強化値（+$maxBlockLevel）です';
    if (material == null || material == target) {
      return '素材にできる${target.type.label}がありません（空きの重複カードが必要）';
    }
    if (material.type != target.type) return '同じコードブロックしか素材にできません';
    if (material.level > target.level) return '強化値の高いカードは素材にできません';
    if (fileUsing(material.id) != null) return '素材がファイルで使用中です';
    return null;
  }

  /// Uses up [material] (a duplicate of [target] not in any file) to give
  /// [target] +1. Returns an error message on failure.
  String? fuse(OwnedBlock target, OwnedBlock? material) {
    final error = fuseError(target, material);
    if (error != null) return error;
    inventory.remove(material);
    target.level++;
    notifyListeners();
    return null;
  }

  /// The copy that fusing the card [t] +[level] raises: one in a file if
  /// any (so the file gets stronger), else any copy at that level.
  OwnedBlock? cardFusionTarget(BlockType t, int level) {
    final copies = copiesAt(t, level);
    if (copies.isEmpty) return null;
    return copies.firstWhere(
      (b) => fileUsing(b.id) != null,
      orElse: () => copies.first,
    );
  }

  /// Fuses the card [t] +[level] once: one copy at that level gets +1 and
  /// a spare duplicate (picked as [fusionMaterial] does) is used up.
  String? fuseCard(BlockType t, int level) {
    final target = cardFusionTarget(t, level);
    if (target == null) return '${blockName(t, level)}を持っていません';
    return fuse(target, fusionMaterial(t, target));
  }

  /// Fuses [t] once, picking the target and material as
  /// [fusionTarget] and [fusionMaterial] do.
  String? fuseType(BlockType t) {
    final target = fusionTarget(t);
    if (target == null) {
      return inventory.any((b) => b.type == t)
          ? '最大強化値（+$maxBlockLevel）です'
          : '${t.label}を持っていません';
    }
    return fuse(target, fusionMaterial(t, target));
  }

  double costOf(SavedFile f) => toProgram(f).totalCostGb;

  SavedFile createFile() {
    var n = files.length + 1;
    while (files.any((f) => f.name == 'file$n.prg')) {
      n++;
    }
    final f = SavedFile(name: 'file$n.prg');
    files.add(f);
    notifyListeners();
    return f;
  }

  void deleteFile(SavedFile f) {
    files.remove(f);
    for (var i = 0; i < ramAssignment.length; i++) {
      if (ramAssignment[i] == f) ramAssignment[i] = null;
    }
    notifyListeners();
  }

  /// Why [t] cannot be added to [f], or null if it can.
  /// With [level], only copies at that fusion level count.
  String? addBlockError(SavedFile f, BlockType t, {int? level}) {
    final free = level == null ? freeCount(t) : freeCountAt(t, level);
    if (free == 0) {
      final name = level == null ? t.label : blockName(t, level);
      return '$nameの空きがありません（他のファイルで使用中）';
    }
    if (f.blockIds.length >= hardware.ssdBlocks) {
      return 'SSDがいっぱいです（ブロック容量 ${hardware.ssdBlocks}ブロックまで）';
    }
    if (costOf(f) + t.costGb > maxRamGb + 1e-9) {
      return 'RAMが足りません（${gb(costOf(f) + t.costGb)}/${gb(maxRamGb)}GB）';
    }
    return null;
  }

  /// Appends a free copy of [t] to [f]: one at [level] if given, else the
  /// strongest free copy. Returns an error message on failure.
  String? addBlock(SavedFile f, BlockType t, {int? level}) {
    final error = addBlockError(f, t, level: level);
    if (error != null) return error;
    final free = copiesOf(t).firstWhere(
      (b) => fileUsing(b.id) == null && (level == null || b.level == level),
    );
    f.blockIds.add(free.id);
    notifyListeners();
    return null;
  }

  void removeBlockAt(SavedFile f, int index) {
    f.blockIds.removeAt(index);
    notifyListeners();
  }

  void moveBlock(SavedFile f, int from, int to) {
    if (to < 0 || to >= f.blockIds.length) return;
    final id = f.blockIds.removeAt(from);
    f.blockIds.insert(to, id);
    notifyListeners();
  }

  void renameFile(SavedFile f, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    f.name = trimmed.endsWith('.prg') ? trimmed : '$trimmed.prg';
    notifyListeners();
  }

  // ---- RAM / run --------------------------------------------------------------

  /// RAM slot index running [f], or null.
  int? ramSlotOf(SavedFile f) {
    final i = ramAssignment.indexOf(f);
    return i < 0 ? null : i;
  }

  /// Puts [f] (or nothing) on RAM [slot]. A file runs on one RAM at a time.
  /// Returns an error message if [f] does not fit that RAM stick.
  String? assignRam(int slot, SavedFile? f) {
    if (f != null) {
      final errors = toProgram(f)
          .validate(ssdBlocks: hardware.ssdBlocks, ramGb: hardware.ramGb[slot]);
      if (errors.isNotEmpty) return errors.join(' / ');
      for (var i = 0; i < ramAssignment.length; i++) {
        if (ramAssignment[i] == f) ramAssignment[i] = null;
      }
    }
    ramAssignment[slot] = f;
    notifyListeners();
    return null;
  }

  /// Files to hand the battle engine, in RAM order. Empty RAM slots and
  /// files that no longer fit are skipped.
  List<ProgramFile> get runFiles {
    final out = <ProgramFile>[];
    for (var i = 0; i < ramAssignment.length; i++) {
      final f = ramAssignment[i];
      if (f == null) continue;
      final p = toProgram(f);
      if (p
          .validate(ssdBlocks: hardware.ssdBlocks, ramGb: hardware.ramGb[i])
          .isEmpty) {
        out.add(p);
      }
    }
    return out;
  }

  /// Hardware matching [runFiles] (RAM sticks that actually run a file),
  /// since the battle engine pairs file i with RAM stick i.
  Hardware get runHardware {
    final ram = <double>[];
    for (var i = 0; i < ramAssignment.length; i++) {
      final f = ramAssignment[i];
      if (f == null) continue;
      if (toProgram(f)
          .validate(ssdBlocks: hardware.ssdBlocks, ramGb: hardware.ramGb[i])
          .isEmpty) {
        ram.add(hardware.ramGb[i]);
      }
    }
    return Hardware(
      cpuSpeed: hardware.cpuSpeed,
      ramGb: ram.isEmpty ? hardware.ramGb : ram,
      ssdBlocks: hardware.ssdBlocks,
    );
  }

  // ---- save data ------------------------------------------------------------

  /// Everything needed to rebuild this state, as JSON-safe values.
  Map<String, Object?> toJson() => {
    'version': saveVersion,
    'gold': gold,
    'bestFloor': bestFloor,
    'startFloor': startFloor,
    'nextBlockId': _nextId,
    'blocks': [
      for (final b in inventory)
        {'id': b.id, 'type': b.type.name, if (b.level > 0) 'level': b.level},
    ],
    'files': [
      for (final f in files)
        {
          'name': f.name,
          'note': f.note,
          'blocks': [...f.blockIds],
        },
    ],
    'ram': [for (final f in ramAssignment) f == null ? null : files.indexOf(f)],
    'rig': rig.toJson(),
  };

  /// Replaces this state with saved [json] and notifies listeners.
  ///
  /// Throws [FormatException] if [json] is from a newer, unknown version.
  /// Unknown block types are dropped (and taken out of files), and RAM
  /// slots are matched to the fitted RAM sticks.
  void restore(Map<String, Object?> json) {
    final version = json['version'];
    if (version is! int || version < 1 || version > saveVersion) {
      throw FormatException('Unsupported save version: $version');
    }
    final types = BlockType.values.asNameMap();
    final blocks = <OwnedBlock>[
      for (final e in (json['blocks'] as List).cast<Map>())
        if (types[e['type']] case final t?)
          OwnedBlock(
            e['id'] as int,
            t,
            // Older saves have no level.
            level: ((e['level'] as int?) ?? 0).clamp(0, maxBlockLevel),
          ),
    ];
    final ids = {for (final b in blocks) b.id};
    final used = <int>{};
    final loadedFiles = <SavedFile>[
      for (final e in (json['files'] as List).cast<Map>())
        SavedFile(
          name: e['name'] as String,
          note: e['note'] as String? ?? '',
          blockIds: [
            for (final id in (e['blocks'] as List).cast<int>())
              if (ids.contains(id) && used.add(id)) id,
          ],
        ),
    ];

    rig.restore((json['rig'] as Map).cast<String, Object?>());
    gold = json['gold'] as int;
    bestFloor = json['bestFloor'] as int;
    // Older saves have no start floor; locked values fall back to 1F.
    _startFloor = (json['startFloor'] as int?) ?? 1;
    if (!startFloorOptions.contains(_startFloor)) _startFloor = 1;
    inventory
      ..clear()
      ..addAll(blocks);
    files
      ..clear()
      ..addAll(loadedFiles);
    final maxId = blocks.fold(0, (m, b) => math.max(m, b.id));
    _nextId = math.max((json['nextBlockId'] as int?) ?? 0, maxId + 1);

    final ram = (json['ram'] as List? ?? const []).cast<int?>();
    ramAssignment = [
      for (var i = 0; i < hardware.ramCount; i++)
        i < ram.length && ram[i] != null && ram[i]! < files.length
            ? files[ram[i]!]
            : null,
    ];
    notifyListeners();
  }

  /// Starts over with a brand-new game (for testing).
  void reset() => restore(GameState().toJson());

  /// Records a finished run and returns the gold earned.
  int recordRun(int floorReached) {
    final reward = goldForFloor(floorReached);
    gold += reward;
    bestFloor = math.max(bestFloor, floorReached);
    notifyListeners();
    return reward;
  }

  // ---- data mining (gacha) ------------------------------------------------

  /// Spends gold and adds [count] random blocks. Returns null if the player
  /// cannot afford it.
  List<BlockType>? mine(int count) {
    final price = count >= 10 ? gachaTenPrice : gachaSinglePrice * count;
    if (gold < price) return null;
    gold -= price;
    final got = [for (var i = 0; i < count; i++) _rollBlock()];
    for (final t in got) {
      _addOwned(t);
    }
    notifyListeners();
    return got;
  }

  /// Drop rate of each rarity that has blocks, as a fraction.
  static Map<Rarity, double> get effectiveRates {
    final present = {for (final t in BlockType.values) rarityOf(t)};
    final weights = {
      for (final e in gachaRates.entries)
        if (present.contains(e.key)) e.key: e.value,
    };
    final total = weights.values.fold(0, (a, b) => a + b);
    return {for (final e in weights.entries) e.key: e.value / total};
  }

  BlockType _rollBlock() {
    var roll = _random.nextDouble();
    var rarity = effectiveRates.keys.last;
    for (final e in effectiveRates.entries) {
      if (roll < e.value) {
        rarity = e.key;
        break;
      }
      roll -= e.value;
    }
    final pool = BlockType.values.where((t) => rarityOf(t) == rarity).toList();
    return pool[_random.nextInt(pool.length)];
  }

  // ---- parts shop and fitting -------------------------------------------------

  /// Why [spec] cannot be bought, or null.
  String? buyPartError(PartSpec spec) =>
      gold < spec.price ? 'ゴールドが足りません' : null;

  /// Buys one [spec]; it goes to the spare parts, not onto the HARD.
  String? buyPart(PartSpec spec) {
    final error = buyPartError(spec);
    if (error != null) return error;
    gold -= spec.price;
    rig.add(spec);
    notifyListeners();
    return null;
  }

  /// Why the HARD cannot be upgraded, or null.
  String? upgradeBoardError() {
    final next = rig.nextBoard;
    if (next == null) return '最大レベルです';
    if (gold < next.price) return 'ゴールドが足りません';
    return null;
  }

  String? upgradeBoard() {
    final error = upgradeBoardError();
    if (error != null) return error;
    gold -= rig.nextBoard!.price;
    rig.boardIndex++;
    notifyListeners();
    return null;
  }

  /// Fits a spare part, swapping out [replacing] if given.
  String? fitPart(OwnedPart p, {OwnedPart? replacing}) {
    final error = rig.fit(p, replacing: replacing);
    if (error != null) return error;
    // A swapped RAM keeps its slot (and file); a new RAM gets an empty slot.
    if (p.spec.kind == PartKind.ram && replacing == null) {
      ramAssignment.add(null);
    }
    notifyListeners();
    return null;
  }

  /// Takes a part off the HARD. Removing a RAM also frees its file slot.
  String? removePart(OwnedPart p) {
    final ramIndex = rig.ramIndexOf(p);
    final error = rig.remove(p);
    if (error != null) return error;
    if (ramIndex >= 0) ramAssignment.removeAt(ramIndex);
    notifyListeners();
    return null;
  }
}

/// Makes the [GameState] available to every screen below it.
class GameScope extends InheritedNotifier<GameState> {
  const GameScope({super.key, required GameState state, required super.child})
    : super(notifier: state);

  static GameState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameScope>()!.notifier!;
}
