import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../battle/balance.dart';
import '../battle/blocks.dart';
import '../battle/hardware.dart';
import '../battle/program.dart';
import 'appearance.dart';
import 'catalog.dart';
import 'jst_clock.dart';
import 'parts.dart';
import '../l10n/l10n.dart';
import '../l10n/numbers.dart';

/// One owned copy of a code block (a card). Each copy can sit in at most
/// one file.
class OwnedBlock {
  OwnedBlock(this.id, this.type, {this.level = 0});
  final int id;
  final BlockType type;

  /// Fusion level (強化値), 0 to [GameState.levelCapOf].
  int level;
}

/// A card kind: one block at one fusion level. Copies of the same block at
/// different levels are different cards.
typedef CardKind = ({BlockType type, int level});

/// A saved program file: an ordered list of owned block ids.
class SavedFile {
  SavedFile({
    required this.name,
    this.note = '',
    this.icon = defaultFileIcon,
    this.color = 0,
    List<int>? blockIds,
  }) : blockIds = blockIds ?? [];

  String name;
  String note;

  /// Key of the file's icon in the program list (see `fileIcons` in the UI).
  String icon;

  /// Index of the icon colour in the program list (see `fileColors`).
  int color;
  final List<int> blockIds;
}

/// The blocks of a file at one moment, and whether it was the program picked
/// to run (undo / redo in the editor).
typedef FileLayout = ({List<int> blockIds, bool selected});

/// Icon a new file gets unless another is picked.
const defaultFileIcon = 'file';

/// Longest file name, in characters, without the `.prg`.
const maxFileName = 24;

/// What a gacha pull is paid with. Normal gacha: gold or an ad. Rare and
/// 究極 gacha: gold or metal ("chip" here, spec on Notion, 5.3).
enum GachaCurrency { gold, chip, ad }

/// The gachas (データマイニング). Prices, rates and guarantees are
/// PLACEHOLDERS from the spec (Notion, 5.3).
enum GachaKind {
  normal(
    label: 'ノーマル',
    singleGold: 2000,
    tenGold: 18000,
    singleChip: null,
    tenChip: null,
    allowsAd: true,
    rates: {
      Rarity.c: 500,
      Rarity.uc: 250,
      Rarity.r: 130,
      Rarity.sr: 70,
      Rarity.ssr: 35,
      Rarity.lr: 12,
      Rarity.xr: 3,
    },
    tenGuarantee: Rarity.sr,
    unlockFloor: 0,
  ),
  rare(
    label: 'レア',
    singleGold: 10000,
    tenGold: 90000,
    singleChip: 1,
    tenChip: 10,
    allowsAd: false,
    rates: {
      Rarity.r: 550,
      Rarity.sr: 280,
      Rarity.ssr: 120,
      Rarity.lr: 40,
      Rarity.xr: 10,
    },
    tenGuarantee: Rarity.ssr,
    unlockFloor: 0,
  ),

  /// Opens with the expansion ([GameState.expansionUnlocked]), and the only
  /// gacha with ZR and the 50 new chips.
  ultimate(
    label: '究極',
    singleGold: 100000,
    tenGold: 900000,
    singleChip: 1,
    tenChip: 10,
    allowsAd: false,
    rates: {
      Rarity.sr: 300,
      Rarity.ssr: 280,
      Rarity.lr: 220,
      Rarity.xr: 150,
      Rarity.zr: 50,
    },
    tenGuarantee: Rarity.xr,
    unlockFloor: 0,
  );

  const GachaKind({
    required this._label,
    required this.singleGold,
    required this.tenGold,
    required this.singleChip,
    required this.tenChip,
    required this.allowsAd,
    required this.rates,
    required this.tenGuarantee,
    required this.unlockFloor,
  });

  final String _label;
  String get label => trData(_label);
  final int singleGold;
  final int tenGold;

  /// Chips per pull; null when this gacha does not take chips.
  final int? singleChip;
  final int? tenChip;

  /// Whether watching an ad pays for a pull (normal gacha only).
  final bool allowsAd;

  /// Currencies this gacha takes.
  List<GachaCurrency> get currencies => [
    GachaCurrency.gold,
    if (singleChip != null) GachaCurrency.chip,
    if (allowsAd) GachaCurrency.ad,
  ];

  /// Drop weight per rarity, adding up to 1000. Rarities with no blocks yet
  /// are left out and the rest are re-weighted.
  final Map<Rarity, int> rates;

  /// A 10-pull always holds at least one block of this rarity or higher.
  final Rarity tenGuarantee;

  /// Best floor needed before this gacha opens.
  final int unlockFloor;

  /// Price of [count] pulls (1 or 10) in [currency]. An ad pull costs one
  /// of the day's (1-pull) or week's (10-pull) free ad pulls.
  int price(int count, GachaCurrency currency) => switch (currency) {
    GachaCurrency.gold => count >= 10 ? tenGold : singleGold * count,
    GachaCurrency.chip =>
      count >= 10 ? (tenChip ?? 0) : (singleChip ?? 0) * count,
    GachaCurrency.ad => 1,
  };

  /// Drop rate of each rarity that has blocks, as a fraction.
  Map<Rarity, double> get effectiveRates => _normalize(rates);

  /// Rates for the guaranteed slot of a 10-pull: only [tenGuarantee] or
  /// higher, re-weighted.
  Map<Rarity, double> get guaranteeRates => _normalize({
    for (final e in rates.entries)
      if (e.key.index >= tenGuarantee.index) e.key: e.value,
  });

  static Map<Rarity, double> _normalize(Map<Rarity, int> rates) {
    final present = {for (final t in BlockType.values) rarityOf(t)};
    final weights = {
      for (final e in rates.entries)
        if (present.contains(e.key)) e.key: e.value,
    };
    final total = weights.values.fold(0, (a, b) => a + b);
    return {for (final e in weights.entries) e.key: e.value / total};
  }
}

/// Normal gacha prices in gold, kept for older callers.
final int gachaSinglePrice = GachaKind.normal.singleGold;
final int gachaTenPrice = GachaKind.normal.tenGold;

/// Normal gacha drop weights (C 50%, UC 25%, R 13%, SR 7%, SSR 3.5%,
/// LR 1.2%, XR 0.3%).
final Map<Rarity, int> gachaRates = GachaKind.normal.rates;

/// Chance that a beaten boss (the mid-boss every 10 floors or the big boss
/// every 100) drops metal, rolled each time one is beaten. One metal pays
/// for one pull of the rare or the 究極 gacha.
const double bossMetalDropChance = 0.01;

/// Metal from one boss drop.
const int bossMetalDrop = 1;

/// Chance that clearing a floor in battle drops a chip, by enemy rank.
/// Kept well below what the same floors' gold buys at the normal gacha
/// (one pull is 2,000 gold). PLACEHOLDER.
const Map<EnemyRank, double> battleChipDropChance = {
  EnemyRank.normal: 0.005,
  EnemyRank.midBoss: 0.03,
  EnemyRank.boss: 0.15,
};

/// Rarity of a chip dropped in battle, per mille. Lower than the normal
/// gacha at every rank above UC (R 9% vs 13%, SR 3% vs 7%, SSR 0.9% vs
/// 3.5%, LR 0.1% vs 1.2%), and XR never drops. PLACEHOLDER.
const Map<Rarity, int> battleDropRates = {
  Rarity.c: 620,
  Rarity.uc: 250,
  Rarity.r: 90,
  Rarity.sr: 30,
  Rarity.ssr: 9,
  Rarity.lr: 1,
};

/// Rewards on the reverse side: gold x[reverseGoldMultiplier] and
/// [deepGoldStep] more every 100 floors (x23 at 裏B1000), because enemies get
/// tougher that much faster than on the front, and much better odds of chips
/// and metal. A full 裏 run drops about 35 chips and 5 metal, against 9 and 1
/// on the front.
const int reverseGoldMultiplier = 3;
const int deepGoldStep = 2;
const double reverseBossMetalDropChance = 0.05;
const Map<EnemyRank, double> reverseChipDropChance = {
  EnemyRank.normal: 0.02,
  EnemyRank.midBoss: 0.12,
  EnemyRank.boss: 0.5,
};

/// Rarity of a chip dropped on the reverse side, per mille: R or higher,
/// and XR can drop.
const Map<Rarity, int> reverseDropRates = {
  Rarity.r: 500,
  Rarity.sr: 300,
  Rarity.ssr: 150,
  Rarity.lr: 40,
  Rarity.xr: 10,
};

/// 無限 pays on from where 裏 ends: gold x[endlessGoldMultiplier] on its first
/// floor and [deepGoldStep] more every 100 floors, without end, and the best
/// odds of all. Every 100 floors drop about 7 chips, SR to ZR.
const int endlessGoldMultiplier = 23;
const double endlessBossMetalDropChance = 0.1;
const Map<EnemyRank, double> endlessChipDropChance = {
  EnemyRank.normal: 0.04,
  EnemyRank.midBoss: 0.25,
  EnemyRank.boss: 1,
};
const Map<Rarity, int> endlessDropRates = {
  Rarity.sr: 400,
  Rarity.ssr: 330,
  Rarity.lr: 180,
  Rarity.xr: 80,
  Rarity.zr: 10,
};

double chipDropChanceFor(EnemyRank rank, [Tower tower = Tower.front]) =>
    switch (tower) {
      Tower.front => battleChipDropChance,
      Tower.reverse => reverseChipDropChance,
      Tower.endless => endlessChipDropChance,
    }[rank]!;

Map<Rarity, int> chipDropRatesFor([Tower tower = Tower.front]) =>
    switch (tower) {
      Tower.front => battleDropRates,
      Tower.reverse => reverseDropRates,
      Tower.endless => endlessDropRates,
    };

double metalDropChanceFor([Tower tower = Tower.front]) => switch (tower) {
  Tower.front => bossMetalDropChance,
  Tower.reverse => reverseBossMetalDropChance,
  Tower.endless => endlessBossMetalDropChance,
};

/// Free normal gacha pulls from ads: 1-pulls per day, 10-pulls per week
/// (spec on Notion, 5.3 / 5.5).
const int adSinglePullsPerDay = 3;
const int adTenPullsPerWeek = 1;

/// Daily bonus gold from an ad, once a day. PLACEHOLDER (spec 5.5).
const int dailyBonusGold = 1000;

/// Gold a brand-new game starts with.
const int startingGold = 20000;

/// Floors with a big boss.
const int bigBossInterval = 100;

/// How many times the gold of the front [floor] pays on [tower].
int goldMultiplierFor(int floor, [Tower tower = Tower.front]) =>
    switch (tower) {
      Tower.front => 1,
      Tower.reverse => reverseGoldMultiplier + deepGoldStep * (floor ~/ 100),
      Tower.endless => endlessGoldMultiplier + deepGoldStep * (floor ~/ 100),
    };

/// Gold for clearing [floor] once: `15 + floor ~/ 8`, x5 for a mid-boss
/// and x20 for a big boss (spec on Notion, 5.1, raised about 1.5x), and
/// x[goldMultiplierFor] past the front. PLACEHOLDER.
int goldForFloor(int floor, [Tower tower = Tower.front]) {
  final base = (15 + floor ~/ 8) * goldMultiplierFor(floor, tower);
  return switch (rankForFloor(floor)) {
    EnemyRank.normal => base,
    EnemyRank.midBoss => base * 5,
    EnemyRank.boss => base * 20,
  };
}

/// Gold for a run that started on [startFloor] and fully cleared every
/// floor up to [floorsCleared]: the sum of [goldForFloor] over the floors
/// cleared in this run. The floor the run ended on pays nothing.
int goldForRun(int startFloor, int floorsCleared, [Tower tower = Tower.front]) {
  var total = 0;
  for (var f = math.max(1, startFloor); f <= floorsCleared; f++) {
    total += goldForFloor(f, tower);
  }
  return total;
}

/// What a finished run paid out.
///
/// [chips] is metal (the other gacha currency); [drops] are code chips that
/// dropped in battle and were added to the inventory.
typedef RunReward = ({int gold, int chips, List<BlockType> drops});

/// Version of the save format written by [GameState.toJson]. Bump it when
/// the format changes and teach [GameState.restore] to read older versions.
/// v2: energy replaced by chips, ad limits, ad removal and transfer state.
/// v3: persistent chip discoveries and per-rarity analysis fragments.
/// v4: boss time trial records (retired in v5; ignored when read).
/// v5: remember completion of the interactive introduction.
const int saveVersion = 5;

/// Player progress shared by every tab. Saved on the device by
/// `GameAutosave` (see save_store.dart).
class GameState extends ChangeNotifier {
  GameState({
    this.gold = startingGold,
    this.chips = 0,
    this.bestFloor = 0,
    int? bestCleared,
    Hardware? hardware,
    List<BlockType>? inventory,
    List<SavedFile>? files,
    math.Random? random,
    DateTime Function()? clock,
  }) : _random = random ?? math.Random(),
       clock = clock ?? DateTime.now,
       bestCleared = bestCleared ?? math.max(0, bestFloor - 1),
       rig = hardware == null ? Rig() : Rig.fromHardware(hardware) {
    for (final t in inventory ?? _starterInventory) {
      _addOwned(t);
    }
    this.files.addAll(files ?? []);
    if (files == null) {
      final main = SavedFile(
        name: 'main.prg',
        note: tr('メイン火力', 'Main firepower'),
      );
      this.files.add(main);
      for (final t in [
        BlockType.normalAttack,
        BlockType.normalAttack,
        BlockType.normalAttack,
      ]) {
        addBlock(main, t);
      }
    }
    if (this.files.isNotEmpty) _selectedProgram = this.files.first;
  }

  /// Starter chips: three 通常攻撃 (all in main.prg) and one MOD 微調整 as a
  /// spare to try out. main.prg alone, on the starter CPU (VORTEX Mrk-1,
  /// 0.8x), stops at the B20 mid-boss.
  static const _starterInventory = [
    BlockType.normalAttack,
    BlockType.normalAttack,
    BlockType.normalAttack,
    BlockType.tweak,
  ];

  final math.Random _random;

  /// Device clock, for the daily (0:00 JST) and weekly limits.
  final DateTime Function() clock;
  int gold;

  /// Metal, dropped by beaten bosses. 1 metal = 1 pull of the rare or the
  /// 究極 gacha.
  int chips;
  int bestFloor;

  /// Highest floor ever fully cleared.
  int bestCleared;

  /// The same records on the reverse side (裏) and in 無限.
  int reverseBestFloor = 0;
  int reverseBestCleared = 0;
  int endlessBestFloor = 0;
  int endlessBestCleared = 0;

  int bestFloorOn(Tower t) => switch (t) {
    Tower.front => bestFloor,
    Tower.reverse => reverseBestFloor,
    Tower.endless => endlessBestFloor,
  };
  int bestClearedOn(Tower t) => switch (t) {
    Tower.front => bestCleared,
    Tower.reverse => reverseBestCleared,
    Tower.endless => endlessBestCleared,
  };

  /// 裏 opens once B1000 has been cleared, and 無限 once 裏B1000 has.
  bool get reverseUnlocked => bestCleared >= maxFloor;
  bool get endlessUnlocked => reverseUnlocked && reverseBestCleared >= maxFloor;

  bool isTowerOpen(Tower t) => switch (t) {
    Tower.front => true,
    Tower.reverse => reverseUnlocked,
    Tower.endless => endlessUnlocked,
  };

  /// The sides a dive can go to by now.
  List<Tower> get openTowers => [...Tower.values.where(isTowerOpen)];

  Tower _tower = Tower.front;

  /// The side the next dive goes to (ホームの表/裏/無限).
  Tower get tower => isTowerOpen(_tower) ? _tower : Tower.front;

  /// The new stock that comes in after the first dive into 裏: the last HARD
  /// level with its GPU slot, GPUs and bigger parts, the 究極 gacha with 50
  /// new chips, and UR, made from ZR fragments.
  bool get expansionUnlocked => reverseBestFloor > 0;

  /// Whether the player has looked at the new stock in the shop.
  bool newStockSeen = false;

  /// The shop has new stock nobody has looked at yet.
  bool get hasNewStock => expansionUnlocked && !newStockSeen;
  void markNewStockSeen() {
    if (!hasNewStock) return;
    newStockSeen = true;
    notifyListeners();
  }

  /// Switches sides. Returns false while [t] is locked.
  bool setTower(Tower t) {
    if (!isTowerOpen(t)) return false;
    if (t == _tower) return true;
    _tower = t;
    notifyListeners();
    return true;
  }

  // ---- ads and ad removal (spec on Notion, 5.5) ------------------------------

  /// Whether ad removal (500 yen, one-time) is bought on this device. Comes
  /// from the store's purchase info, so it is not part of a data transfer.
  bool adsRemoved = false;

  /// Whether double gold (500 yen, one-time) is bought on this device: gold
  /// from dives and the daily bonus is doubled, on top of 報酬2倍 from an ad.
  /// Like [adsRemoved], it is not part of a data transfer.
  bool doubleGold = false;

  /// What earned gold is multiplied by.
  int get goldFactor => doubleGold ? 2 : 1;

  /// Gold the daily bonus pays now.
  int get dailyBonus => dailyBonusGold * goldFactor;

  /// Look of the app (設定 → デザイン). Saved and carried over by a transfer.
  DesignTheme design = DesignTheme.terminal;

  /// Accent colour of the design (設定 → アクセント色).
  AccentChoice accent = AccentChoice.standard;

  /// Music and sound effects (設定 → サウンド). Saved and carried over by a
  /// transfer.
  bool bgmOn = true;
  bool seOn = true;

  /// Loudness of the music and the effects, 0 (silent) to 1 (full).
  double bgmVolume = 1;
  double seVolume = 1;

  /// Chip order picked with 並び替え in the chip list and in the program
  /// editor. Saved, so the choice stays after a restart.
  BlockSort listSort = BlockSort.standard;
  BlockSort editorSort = BlockSort.standard;

  /// Whether chips show their 詳細説明 (examples and special cases). Folded
  /// away until the player opens it once, on any chip; saved.
  bool chipDetailsOpen = false;

  /// Whether the program editor shows, left of every chip, what is saved up
  /// for the next attack there. Saved.
  bool boostTotalsOn = true;

  /// Language picked in 設定 → 言語, or null to follow the device
  /// ([deviceLanguage]). Saved and carried over by a transfer.
  AppLanguage? languageChoice;

  /// Language of the texts.
  AppLanguage get language => languageChoice ?? deviceLanguage;

  int _adSingleDay = -1;
  int _adSingleUsed = 0;
  int _adTenWeek = -1;
  int _adTenUsed = 0;
  int _dailyBonusDay = -1;

  // ---- data transfer (spec on Notion, 5.7) -----------------------------------

  /// ID of an upload waiting to be picked up by another device. While set,
  /// this device is locked on the transfer screen.
  String? pendingTransferId;

  /// Day (0:00 JST) of the last upload; one upload per day.
  int _lastTransferDay = -1;

  /// Wrong ID entries in a row, and when the 1-hour lock ends.
  int transferFailures = 0;
  DateTime? transferLockedUntil;

  /// The start floor picked on each side.
  final Map<Tower, int> _startFloors = {};

  int _startFloorOn(Tower t) {
    final picked = _startFloors[t] ?? 1;
    return startFloorOptionsFor(bestFloorOn(t), t).contains(picked)
        ? picked
        : 1;
  }

  /// Floor the next dive starts from on the current [tower]. Always one of
  /// [startFloorOptions].
  int get startFloor => _startFloorOn(tower);

  /// Floors the player can start a dive from, based on the best floor of
  /// the current [tower].
  List<int> get startFloorOptions =>
      startFloorOptionsFor(bestFloorOn(tower), tower);

  /// [startFloorOptions] as they are listed to the player. 無限 can give
  /// hundreds of them: then only every 100th floor, the last ten steps and
  /// the one picked.
  List<int> get startFloorChoices {
    final all = startFloorOptions;
    if (all.length <= maxFloor ~/ startFloorStep) return all;
    final recent = all[all.length - 10];
    return [
      for (final f in all)
        if (f == 1 || f % 100 == 0 || f >= recent || f == startFloor) f,
    ];
  }

  /// Picks the start floor. Returns false if [floor] is not unlocked.
  bool setStartFloor(int floor) {
    if (!startFloorOptions.contains(floor)) return false;
    _startFloors[tower] = floor;
    notifyListeners();
    return true;
  }

  /// Owned and fitted hardware parts.
  final Rig rig;

  /// Hardware built from the fitted parts.
  Hardware get hardware => rig.hardware;

  /// Power used by the fitted parts and the power supply's budget, in W.
  int get powerUsed => rig.powerUsed;
  int get powerLimit => rig.powerLimit;

  final List<OwnedBlock> inventory = [];
  final List<SavedFile> files = [];

  SavedFile? _selectedProgram;
  SavedFile? get selectedProgram => _selectedProgram;

  final _discovered = <BlockType>{};
  final _fragments = <Rarity, int>{};
  static const copyCost = 5;
  int get discoveredCount => _discovered.length;

  /// The 図鑑: by category, and by number (rarity order) within each.
  List<BlockType> get archiveEntries => [
    for (final category in BlockCategory.values)
      ...BlockType.values
          .where((t) => t.category == category && _listed(t))
          .toList()
        ..sort((a, b) => archiveNo(a) - archiveNo(b)),
  ];

  /// Whether the 図鑑 has a place for [t]: the chips that can be found by
  /// now, and every one that was found. UR shows up only once found.
  bool _listed(BlockType t) =>
      discovered(t) ||
      (expansionUnlocked ? t.rarity != Rarity.ur : !t.secret && !t.expansion);

  /// Number of [t] in the 図鑑.
  int archiveNo(BlockType t) => t.archiveNo(expanded: expansionUnlocked);

  /// Rarities that chips turn into fragments of by now: C to XR, and ZR from
  /// the first one found or the new stock on. UR has none.
  List<Rarity> get fragmentTiers => [
    ...Rarity.publicTiers,
    if (expansionUnlocked || _discovered.any((t) => t.rarity == Rarity.zr))
      Rarity.zr,
  ];

  /// Whether fragments of [source] can make a chip of the next rarity. ZR
  /// waits for the new stock, which brings in UR.
  bool canSynthesize(Rarity source) =>
      fragmentTiers.contains(source) &&
      (source != Rarity.zr || expansionUnlocked);

  bool needsTutorial = false;
  void finishTutorial() {
    needsTutorial = false;
    notifyListeners();
  }

  /// Whether チップ一覧 still has to show its tutorial (the list, 強化合成 and
  /// 解析) when it is opened.
  bool needsChipTutorial = false;
  void finishChipTutorial() {
    if (!needsChipTutorial) return;
    needsChipTutorial = false;
    notifyListeners();
  }

  /// Whether the opening story has been shown. It plays once; after that
  /// a tap on the title goes straight in (設定 can replay it).
  bool storySeen = false;
  void markStorySeen() {
    if (storySeen) return;
    storySeen = true;
    notifyListeners();
  }

  /// Whether the ending story (after B1000 is cleared) has been shown.
  bool endingSeen = false;
  void markEndingSeen() {
    if (endingSeen) return;
    endingSeen = true;
    notifyListeners();
  }

  /// Whether the story after 裏B1000 has been shown.
  bool reverseEndingSeen = false;
  void markReverseEndingSeen() {
    if (reverseEndingSeen) return;
    reverseEndingSeen = true;
    notifyListeners();
  }

  static const synthesisCost = 5;

  /// How many chips the fragments of [source] in hand can make.
  int synthesizable(Rarity source) =>
      canSynthesize(source) ? fragments(source) ~/ synthesisCost : 0;

  /// Turns [synthesisCost] fragments of [source] into a random chip of the
  /// next rarity. Null, with nothing spent, when that is not possible.
  BlockType? synthesize(Rarity source) => synthesizeMany(source, 1)?.first;

  /// 一括合成: [synthesize], [count] times at once. Null, with nothing spent,
  /// unless there are fragments for all of them.
  List<BlockType>? synthesizeMany(Rarity source, int count) {
    if (count < 1 || count > synthesizable(source)) return null;
    _fragments[source] = fragments(source) - synthesisCost * count;
    final results = [
      for (var i = 0; i < count; i++)
        _rollBlock({source.next!: 1}, expansion: expansionUnlocked),
    ];
    results.forEach(_addOwned);
    notifyListeners();
    return results;
  }

  bool discovered(BlockType t) => _discovered.contains(t);
  int fragments(Rarity rarity) => _fragments[rarity] ?? 0;

  /// Copies of [t] at [level] that can be analyzed: every one not in a
  /// file, the last copy included (the archive keeps its entry). Only
  /// rarities with fragments ([fragmentTiers]) can be analyzed, and no
  /// favorites.
  int analyzable(BlockType t, [int level = 0]) =>
      fragmentTiers.contains(t.rarity) && !isFavorite((type: t, level: level))
      ? freeCountAt(t, level)
      : 0;

  /// Fragments for one chip at [level]: reaching +N uses up at least N
  /// extra copies, and those count too.
  static int fragmentsPerChip(int level) => level + 1;

  bool analyzeChips(BlockType t, int count, [int level = 0]) =>
      analyzeMany({(type: t, level: level): count});

  /// Fragments that analyzing [picks] (copies per card) gives, by rarity.
  static Map<Rarity, int> fragmentsFor(Map<CardKind, int> picks) {
    final gain = <Rarity, int>{};
    for (final MapEntry(key: c, value: n) in picks.entries) {
      gain[c.type.rarity] =
          (gain[c.type.rarity] ?? 0) + n * fragmentsPerChip(c.level);
    }
    return gain;
  }

  /// Analyzes several cards at once, [picks] copies of each. Does nothing
  /// and returns false unless every pick can be analyzed.
  bool analyzeMany(Map<CardKind, int> picks) {
    if (picks.isEmpty) return false;
    final spent = <OwnedBlock>{};
    for (final MapEntry(key: c, value: n) in picks.entries) {
      if (n < 1 || n > analyzable(c.type, c.level)) return false;
      spent.addAll(
        copiesAt(c.type, c.level).where((b) => fileUsing(b.id) == null).take(n),
      );
    }
    inventory.removeWhere(spent.contains);
    fragmentsFor(picks).forEach((r, n) => _fragments[r] = fragments(r) + n);
    notifyListeners();
    return true;
  }

  bool duplicateChip(BlockType t) {
    if (!fragmentTiers.contains(t.rarity) ||
        !discovered(t) ||
        fragments(t.rarity) < copyCost) {
      return false;
    }
    _fragments[t.rarity] = fragments(t.rarity) - copyCost;
    _addOwned(t);
    notifyListeners();
    return true;
  }

  /// Adds [types] to the inventory, e.g. the tutorial's practice chips.
  void grantBlocks(Iterable<BlockType> types) {
    for (final t in types) {
      _addOwned(t);
    }
    notifyListeners();
  }

  /// Copies of each chip that [unlockAllChips] makes sure of.
  static const testCopies = 50;

  /// For testing (全チップ解放): finds every chip there is, hidden ones too,
  /// and fills each up to [testCopies] copies at +[maxBlockLevel]. Copies at
  /// other levels stay as they are and do not count.
  void unlockAllChips() {
    for (final t in BlockType.values) {
      final missing = testCopies - ownedCountAt(t, maxBlockLevel);
      for (var i = 0; i < missing; i++) {
        _addOwned(t).level = maxBlockLevel;
      }
    }
    notifyListeners();
  }

  /// Gold that [setTestGold] leaves in hand.
  static const testGold = 1000000000;

  /// For testing (ゴールドを10億に): sets the gold to [testGold].
  void setTestGold() {
    gold = testGold;
    notifyListeners();
  }

  int _nextId = 1;

  OwnedBlock _addOwned(BlockType t) {
    final b = OwnedBlock(_nextId++, t);
    inventory.add(b);
    _discovered.add(t);
    return b;
  }

  OwnedBlock block(int id) => inventory.firstWhere((b) => b.id == id);

  /// All RAM sticks' capacity added together (4GB + 1GB = 5GB). RAM is
  /// pooled, so one file can use up to this much.
  double get maxRamGb => hardware.totalRamGb;

  // ---- program files ------------------------------------------------------

  /// The first file that holds block [id], if any. A copy can be shared by
  /// several files; any file holding it marks it as in use (so it is never
  /// spent as fusion material or analyzed).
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

  /// Inventory is appended in acquisition order. Keep the first surviving
  /// copy of each type/level pair at its original position.
  List<CardKind> get cardKinds =>
      {for (final b in inventory) (type: b.type, level: b.level)}.toList();

  /// Copies of [t] at fusion level [level].
  List<OwnedBlock> copiesAt(BlockType t, int level) => [
    for (final b in inventory)
      if (b.type == t && b.level == level) b,
  ];

  int ownedCountAt(BlockType t, int level) => copiesAt(t, level).length;

  /// Copies of [t] at [level] not placed in any file.
  int freeCountAt(BlockType t, int level) =>
      copiesAt(t, level).where((b) => fileUsing(b.id) == null).length;

  /// Copies of [t] (only those at [level] if given) that can still go into
  /// [f]. A copy can be shared by any number of files, but each copy goes
  /// into one file at most once, so this counts the copies not yet in [f].
  int placeableCount(SavedFile f, BlockType t, {int? level}) => inventory
      .where(
        (b) =>
            b.type == t &&
            (level == null || b.level == level) &&
            !f.blockIds.contains(b.id),
      )
      .length;

  // ---- お気に入り (favorites) ---------------------------------------------------

  /// Cards marked with a star. All copies of such a card are kept: they are
  /// never analyzed and never used up as fusion material. They can still be
  /// raised themselves, and the star moves up with them.
  final _favorites = <CardKind>{};

  bool isFavorite(CardKind c) => _favorites.contains(c);

  /// Puts the star on [c], or takes it off.
  void toggleFavorite(CardKind c) {
    if (!_favorites.remove(c)) {
      if (ownedCountAt(c.type, c.level) == 0) return;
      _favorites.add(c);
    }
    notifyListeners();
  }

  /// After a copy of [from] was raised to +[to]: a star goes along, and stays
  /// on [from] only while there are copies left.
  void _raiseFavorite(CardKind from, int to) {
    if (!isFavorite(from)) return;
    _favorites.add((type: from.type, level: to));
    if (ownedCountAt(from.type, from.level) == 0) _favorites.remove(from);
  }

  /// Whether the only duplicates that could raise the card [t] +[level] are
  /// favorites, which are never used up.
  bool favoritesBlockFusion(BlockType t, int level) {
    final target = cardFusionTarget(t, level);
    if (target == null || level >= levelCapOf(t)) return false;
    return _fusionMaterials(t, target).isEmpty &&
        _spareCopies(t, target).isNotEmpty;
  }

  // ---- 強化合成 (fusion) -------------------------------------------------------

  /// Highest fusion level of [t]: +[maxBlockLevel], and once 無限 is open
  /// +[endlessBlockLevel] for every chip that still gains from it.
  int levelCapOf(BlockType t) =>
      endlessUnlocked && t.growsPastMax ? endlessBlockLevel : maxBlockLevel;

  /// The copy of [t] that fusion raises: the highest level one below
  /// [levelCapOf], or null.
  OwnedBlock? fusionTarget(BlockType t) {
    for (final b in copiesOf(t)) {
      if (b.level < levelCapOf(t)) return b;
    }
    return null;
  }

  String _levelCapText(BlockType t) => endlessUnlocked && !t.growsPastMax
      ? tr(
          'このチップの効果は+$maxBlockLevelで最大です',
          'This chip can do no more past +$maxBlockLevel',
        )
      : tr(
          '最大強化値（+${withCommas(levelCapOf(t))}）です',
          'Already at max level (+${withCommas(levelCapOf(t))})',
        );

  /// The copy of [t] that fusion uses up: a lowest-level copy that is not
  /// [target], not in a file and below [levelCapOf], or null.
  OwnedBlock? fusionMaterial(BlockType t, OwnedBlock target) =>
      _fusionMaterials(t, target).firstOrNull;

  /// Every copy of [t] that fusion could use up for [target], lowest first.
  /// It may be stronger than [target] (+0 and +2 make +3), but a copy at the
  /// highest level is never used up: it could only make another one like it.
  /// Neither is a favorite.
  List<OwnedBlock> _fusionMaterials(BlockType t, OwnedBlock target) => [
    for (final b in _spareCopies(t, target))
      if (!isFavorite((type: t, level: b.level))) b,
  ];

  /// [_fusionMaterials] with the favorites.
  List<OwnedBlock> _spareCopies(BlockType t, OwnedBlock target) {
    final used = {for (final f in files) ...f.blockIds};
    final cap = levelCapOf(t);
    return [
      for (final b in copiesOf(t).reversed)
        if (b != target && !used.contains(b.id) && b.level < cap) b,
    ];
  }

  /// Why [target] cannot be fused with [material], or null if it can.
  String? fuseError(OwnedBlock target, OwnedBlock? material) {
    if (target.level >= levelCapOf(target.type)) {
      return _levelCapText(target.type);
    }
    if (material == null || material == target) {
      return tr(
        '素材にできる${target.type.label}がありません（空きの重複カードが必要）',
        'No ${target.type.label} to use as material (needs a free duplicate)',
      );
    }
    if (material.type != target.type) {
      return tr(
        '同じチップしか素材にできません',
        'Only the same chip can be used as material',
      );
    }
    if (material.level >= levelCapOf(material.type)) {
      return tr(
        '最大まで強化したカードは素材にできません',
        'A chip at max level cannot be material',
      );
    }
    if (fileUsing(material.id) != null) {
      return tr('素材がファイルで使用中です', 'The material is used in a file');
    }
    if (isFavorite((type: material.type, level: material.level))) {
      return favoriteMaterialText;
    }
    return null;
  }

  /// Why a favorite is not used up.
  static String get favoriteMaterialText => tr(
    'お気に入りのチップは素材にできません。星を外すと使えます。',
    'Favorites cannot be material. Remove the star to use them.',
  );

  /// Levels a copy at +[level] gives when it is used up: the number of cards
  /// in it. A single card is +0, so +1 is two cards and +2 is three, and
  /// together those five cards make +4.
  static int fusionGain(int level) => level + 1;

  /// Uses up [material] (a duplicate of [target] not in any file) to raise
  /// [target] by [fusionGain]. Returns an error message on failure.
  String? fuse(OwnedBlock target, OwnedBlock? material) {
    final error = fuseError(target, material);
    if (error != null) return error;
    final from = (type: target.type, level: target.level);
    inventory.remove(material);
    target.level = fusedLevel(target.type, target.level, {material!.level: 1});
    _raiseFavorite(from, target.level);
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

  /// The copies that could be used up to raise the card [t] +[level]: how
  /// many there are at each fusion level, lowest level first.
  Map<int, int> cardFusionMaterials(BlockType t, int level) {
    final target = cardFusionTarget(t, level);
    final copies = <int, int>{};
    if (target == null || level >= levelCapOf(t)) return copies;
    for (final b in _fusionMaterials(t, target)) {
      copies[b.level] = (copies[b.level] ?? 0) + 1;
    }
    return copies;
  }

  /// The level [t] +[level] reaches by using up [picks] (copies per fusion
  /// level). It stops at [levelCapOf].
  int fusedLevel(BlockType t, int level, Map<int, int> picks) {
    var to = level;
    picks.forEach((l, n) => to += n * fusionGain(l));
    return math.min(to, levelCapOf(t));
  }

  /// Why the card [t] +[level] cannot be fused, or null if it can.
  String? fuseCardError(BlockType t, int level) {
    final target = cardFusionTarget(t, level);
    if (target == null) {
      return tr(
        '${blockName(t, level)}を持っていません',
        'You don\'t have ${blockName(t, level)}',
      );
    }
    return fuseError(target, fusionMaterial(t, target));
  }

  /// Raises one copy of the card [t] +[level] to [fusedLevel] by using up
  /// [picks]: how many spare duplicates of each fusion level. Without
  /// [picks] it takes one, as [fusionMaterial] does.
  String? fuseCard(BlockType t, int level, [Map<int, int>? picks]) {
    final error = fuseCardError(t, level);
    if (error != null) return error;
    final target = cardFusionTarget(t, level)!;
    final materials = _fusionMaterials(t, target);
    picks ??= {materials.first.level: 1};
    final spent = <OwnedBlock>{};
    for (final MapEntry(key: l, value: n) in picks.entries) {
      final copies = materials.where((b) => b.level == l).take(n);
      if (n < 0 || copies.length < n) {
        return tr('素材が足りません', 'Not enough duplicates');
      }
      spent.addAll(copies);
    }
    if (spent.isEmpty) return tr('素材が足りません', 'Not enough duplicates');
    // The last copy may go past the highest level, but none may be wasted.
    final gains = [for (final b in spent) fusionGain(b.level)];
    final last = gains.reduce(math.max);
    if (level + gains.reduce((a, b) => a + b) - last >= levelCapOf(t)) {
      return _levelCapText(t);
    }
    final to = fusedLevel(t, level, picks);
    inventory.removeWhere(spent.contains);
    target.level = to;
    _raiseFavorite((type: t, level: level), to);
    notifyListeners();
    return null;
  }

  /// Fuses [t] once, picking the target and material as
  /// [fusionTarget] and [fusionMaterial] do.
  String? fuseType(BlockType t) {
    final target = fusionTarget(t);
    if (target == null) {
      return inventory.any((b) => b.type == t)
          ? _levelCapText(t)
          : tr('${t.label}を持っていません', 'You don\'t have ${t.label}');
    }
    return fuse(target, fusionMaterial(t, target));
  }

  double costOf(SavedFile f) => toProgram(f).totalCostGb;

  /// Name offered for a new file: the first free `fileN.prg`.
  String nextFileName() {
    var n = files.length + 1;
    while (files.any((f) => f.name == 'file$n.prg')) {
      n++;
    }
    return 'file$n.prg';
  }

  /// Adds a new file. Without [name] (or with a blank one) it gets
  /// [nextFileName].
  SavedFile createFile({
    String? name,
    String note = '',
    String icon = defaultFileIcon,
    int color = 0,
  }) {
    final trimmed = name?.trim() ?? '';
    final f = SavedFile(
      name: trimmed.isEmpty ? nextFileName() : _withExt(trimmed),
      note: note.trim(),
      icon: icon,
      color: color,
    );
    files.add(f);
    notifyListeners();
    return f;
  }

  /// Adds a copy of [f] right after it: same chips in the same order, note,
  /// icon and colour, under a free name. The two files share the chips but
  /// are edited separately. The copy is not picked to run.
  SavedFile duplicateFile(SavedFile f) {
    final copy = SavedFile(
      name: _copyName(f.name),
      note: f.note,
      icon: f.icon,
      color: f.color,
      blockIds: [...f.blockIds],
    );
    files.insert(files.indexOf(f) + 1, copy);
    notifyListeners();
    return copy;
  }

  /// Free name for a copy of the file [name]: `boss.prg` gives `boss_2.prg`,
  /// then `boss_3.prg`. Long names are cut to stay within [maxFileName].
  String _copyName(String name) {
    var base = name.replaceFirst(RegExp(r'\.prg$'), '');
    var n = 2;
    final numbered = RegExp(r'^(.+)_(\d{1,6})$').firstMatch(base);
    if (numbered != null) {
      base = numbered[1]!;
      n = int.parse(numbered[2]!) + 1;
    }
    while (true) {
      final suffix = '_$n';
      final kept = base.characters.take(maxFileName - suffix.length);
      final candidate = '$kept$suffix.prg';
      if (!files.any((f) => f.name == candidate)) return candidate;
      n++;
    }
  }

  /// Changes a file's name, description, icon and icon colour. A blank
  /// [name] keeps the old one.
  void updateFileInfo(
    SavedFile f, {
    required String name,
    required String note,
    required String icon,
    required int color,
  }) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) f.name = _withExt(trimmed);
    f.note = note.trim();
    f.icon = icon;
    f.color = color;
    notifyListeners();
  }

  static String _withExt(String name) =>
      name.endsWith('.prg') ? name : '$name.prg';

  /// Whether [f]'s blocks need more RAM than all sticks hold. Such a file
  /// can still be edited and saved, but not run.
  bool isOverRam(SavedFile f) => costOf(f) > maxRamGb + 1e-9;

  void deleteFile(SavedFile f) {
    files.remove(f);
    if (_selectedProgram == f) _selectedProgram = null;
    notifyListeners();
  }

  /// Why [t] cannot be added to [f], or null if it can.
  /// With [level], only copies at that fusion level count.
  String? addBlockError(SavedFile f, BlockType t, {int? level}) {
    if (placeableCount(f, t, level: level) == 0) {
      final name = level == null ? t.label : blockName(t, level);
      return tr(
        '$nameの空きがありません（このファイルで全て使用中）',
        'No free $name (all copies are already in this file)',
      );
    }
    if (f.blockIds.length >= hardware.ssdBlocks) {
      return tr(
        'SSDがいっぱいです（チップ容量 ${hardware.ssdBlocks}チップまで）',
        'The SSD is full (up to ${hardware.ssdBlocks} chips)',
      );
    }
    // Going over the RAM is allowed: the file just can't run until it fits.
    return null;
  }

  /// Adds a copy of [t] that is not yet in [f]: one at [level] if given,
  /// else the strongest such copy. Copies used in other files count too. It goes at position [at] (the blocks from there
  /// move down one), or at the end if [at] is null or past the end.
  /// Returns an error message on failure.
  String? addBlock(SavedFile f, BlockType t, {int? level, int? at}) {
    final error = addBlockError(f, t, level: level);
    if (error != null) return error;
    // Among equally strong copies, reuse one already in another file so
    // that spare copies stay free for fusion and analysis.
    final free =
        (copiesOf(t)..sort(
              (a, b) => b.level != a.level
                  ? b.level.compareTo(a.level)
                  : (fileUsing(a.id) == null ? 1 : 0) -
                        (fileUsing(b.id) == null ? 1 : 0),
            ))
            .firstWhere(
              (b) =>
                  !f.blockIds.contains(b.id) &&
                  (level == null || b.level == level),
            );
    if (at == null || at >= f.blockIds.length) {
      f.blockIds.add(free.id);
    } else {
      f.blockIds.insert(at.clamp(0, f.blockIds.length), free.id);
    }
    _unassignIfOverRam(f);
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

  FileLayout layoutOf(SavedFile f) =>
      (blockIds: [...f.blockIds], selected: _selectedProgram == f);

  /// Puts the blocks of [f] back to [layout]. An edit that went over the RAM
  /// also deselected the file, so undoing it selects the file again.
  void restoreLayout(SavedFile f, FileLayout layout) {
    f.blockIds
      ..clear()
      ..addAll(layout.blockIds);
    if (layout.selected && _selectedProgram == null) _selectedProgram = f;
    _unassignIfOverRam(f);
    notifyListeners();
  }

  void renameFile(SavedFile f, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    f.name = _withExt(trimmed);
    notifyListeners();
  }

  /// A file that no longer fits the RAM is deselected.
  void _unassignIfOverRam(SavedFile f) {
    if (!isOverRam(f)) return;
    if (_selectedProgram == f) _selectedProgram = null;
  }

  // ---- RAM / run --------------------------------------------------------------

  double ramUsedGb() =>
      _selectedProgram == null ? 0 : costOf(_selectedProgram!);

  String? selectProgram(SavedFile? f) {
    if (f != null) {
      if (!files.contains(f)) return tr('ファイルが見つかりません', 'File not found');
      final errors = toProgram(f)
          .validate(ssdBlocks: hardware.ssdBlocks, ramGb: maxRamGb);
      if (errors.isNotEmpty) return errors.join(' / ');
    }
    _selectedProgram = f;
    notifyListeners();
    return null;
  }

  List<ProgramFile> get runFiles {
    final f = _selectedProgram;
    if (f == null) return [];
    final program = toProgram(f);
    return program
            .validate(ssdBlocks: hardware.ssdBlocks, ramGb: maxRamGb)
            .isEmpty
        ? [program]
        : [];
  }

  /// Hardware for the battle engine. RAM is pooled, so this is the fitted
  /// hardware as is.
  Hardware get runHardware => hardware;

  // ---- save data ------------------------------------------------------------

  /// Everything needed to rebuild this state, as JSON-safe values.
  ///
  /// With [forTransfer], leaves out what stays on this device: purchases
  /// (restored from the store instead) and the transfer lock.
  Map<String, Object?> toJson({bool forTransfer = false}) => {
    'version': saveVersion,
    'gold': gold,
    'chips': chips,
    'ads': {
      'singleDay': _adSingleDay,
      'singleUsed': _adSingleUsed,
      'tenWeek': _adTenWeek,
      'tenUsed': _adTenUsed,
      'bonusDay': _dailyBonusDay,
    },
    if (!forTransfer) ...{
      'adsRemoved': adsRemoved,
      'doubleGold': doubleGold,
      'transfer': {
        'pendingId': pendingTransferId,
        'lastDay': _lastTransferDay,
        'failures': transferFailures,
        'lockedUntil': transferLockedUntil?.toUtc().toIso8601String(),
      },
    },
    'settings': {
      'design': design.name,
      'accent': accent.name,
      'bgm': bgmOn,
      'se': seOn,
      'bgmVolume': bgmVolume,
      'seVolume': seVolume,
      'listSort': listSort.name,
      'editorSort': editorSort.name,
      'chipDetails': chipDetailsOpen,
      'boostTotals': boostTotalsOn,
      if (languageChoice != null) 'language': languageChoice!.name,
    },
    'bestFloor': bestFloor,
    'bestCleared': bestCleared,
    'needsTutorial': needsTutorial,
    'needsChipTutorial': needsChipTutorial,
    'storySeen': storySeen,
    'endingSeen': endingSeen,
    'startFloor': _startFloorOn(Tower.front),
    'tower': tower.name,
    'reverse': {
      'bestFloor': reverseBestFloor,
      'bestCleared': reverseBestCleared,
      'startFloor': _startFloorOn(Tower.reverse),
      'endingSeen': reverseEndingSeen,
      'newStockSeen': newStockSeen,
    },
    'endless': {
      'bestFloor': endlessBestFloor,
      'bestCleared': endlessBestCleared,
      'startFloor': _startFloorOn(Tower.endless),
    },
    'discovered': [for (final t in _discovered) t.name],
    'fragments': {for (final e in _fragments.entries) e.key.name: e.value},
    'nextBlockId': _nextId,
    'blocks': [
      for (final b in inventory)
        {'id': b.id, 'type': b.type.name, if (b.level > 0) 'level': b.level},
    ],
    'favorites': [
      for (final c in _favorites)
        {'type': c.type.name, if (c.level > 0) 'level': c.level},
    ],
    'files': [
      for (final f in files)
        {
          'name': f.name,
          'note': f.note,
          if (f.icon != defaultFileIcon) 'icon': f.icon,
          if (f.color != 0) 'color': f.color,
          'blocks': [...f.blockIds],
        },
    ],
    'ram': [if (_selectedProgram != null) files.indexOf(_selectedProgram!)],
    'rig': rig.toJson(),
  };

  /// Replaces this state with saved [json] and notifies listeners.
  ///
  /// Throws [FormatException] if [json] is from a newer, unknown version.
  /// Unknown block types are dropped (and taken out of files), and the first
  /// runnable assignment from legacy multi-RAM saves becomes the device program.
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
            level: ((e['level'] as int?) ?? 0).clamp(0, endlessBlockLevel),
          ),
    ];
    final ids = {for (final b in blocks) b.id};
    // A copy can be in several files, but only once per file.
    final loadedFiles = <SavedFile>[
      for (final e in (json['files'] as List).cast<Map>())
        SavedFile(
          name: e['name'] as String,
          note: e['note'] as String? ?? '',
          icon: e['icon'] as String? ?? defaultFileIcon,
          color: e['color'] as int? ?? 0,
          blockIds: [
            ...{
              for (final id in (e['blocks'] as List).cast<int>())
                if (ids.contains(id)) id,
            },
          ],
        ),
    ];

    rig.restore((json['rig'] as Map).cast<String, Object?>());
    gold = json['gold'] as int;
    bestFloor = json['bestFloor'] as int;
    // v1 saves had energy (5 per first big boss clear, same as chips now):
    // it carries over as chips. Older saves count every floor below the
    // best as cleared so old boss clears pay nothing.
    chips = (json['chips'] as int?) ?? (json['energy'] as int?) ?? 0;
    final ads = (json['ads'] as Map?)?.cast<String, Object?>() ?? const {};
    _adSingleDay = (ads['singleDay'] as int?) ?? -1;
    _adSingleUsed = (ads['singleUsed'] as int?) ?? 0;
    _adTenWeek = (ads['tenWeek'] as int?) ?? -1;
    _adTenUsed = (ads['tenUsed'] as int?) ?? 0;
    _dailyBonusDay = (ads['bonusDay'] as int?) ?? -1;
    adsRemoved = (json['adsRemoved'] as bool?) ?? false;
    doubleGold = (json['doubleGold'] as bool?) ?? false;
    final transfer =
        (json['transfer'] as Map?)?.cast<String, Object?>() ?? const {};
    pendingTransferId = transfer['pendingId'] as String?;
    _lastTransferDay = (transfer['lastDay'] as int?) ?? -1;
    transferFailures = (transfer['failures'] as int?) ?? 0;
    final lockedUntil = transfer['lockedUntil'] as String?;
    transferLockedUntil = lockedUntil == null
        ? null
        : DateTime.tryParse(lockedUntil);
    final settings =
        (json['settings'] as Map?)?.cast<String, Object?>() ?? const {};
    design =
        DesignTheme.values.asNameMap()[settings['design']] ??
        DesignTheme.terminal;
    accent =
        AccentChoice.values.asNameMap()[settings['accent']] ??
        AccentChoice.standard;
    // Older saves have no sound settings: both on.
    bgmOn = settings['bgm'] as bool? ?? true;
    seOn = settings['se'] as bool? ?? true;
    bgmVolume = ((settings['bgmVolume'] as num?) ?? 1).toDouble().clamp(0, 1);
    seVolume = ((settings['seVolume'] as num?) ?? 1).toDouble().clamp(0, 1);
    // Older saves have no chip order: the default.
    final sorts = BlockSort.values.asNameMap();
    listSort = sorts[settings['listSort']] ?? BlockSort.standard;
    editorSort = sorts[settings['editorSort']] ?? BlockSort.standard;
    chipDetailsOpen = settings['chipDetails'] == true;
    boostTotalsOn = settings['boostTotals'] != false;
    // Older saves have no language: follow the device.
    languageChoice = AppLanguage.values.asNameMap()[settings['language']];
    appLanguage = language;
    bestCleared = (json['bestCleared'] as int?) ?? math.max(0, bestFloor - 1);
    needsTutorial = json["needsTutorial"] == true;
    // Saves from before this tutorial existed show it once, too.
    needsChipTutorial = json['needsChipTutorial'] != false;
    // Saves from before these flags were kept: the opening has played on
    // every start, so it counts as seen. The ending is new, so it has not.
    storySeen = json['storySeen'] as bool? ?? true;
    endingSeen = json['endingSeen'] == true;
    // Older saves have no start floor; locked values fall back to 1F.
    _startFloors[Tower.front] = (json['startFloor'] as int?) ?? 1;
    // Saves from before 裏 have none of this: an untouched reverse side.
    final reverse =
        (json['reverse'] as Map?)?.cast<String, Object?>() ?? const {};
    reverseBestFloor = (reverse['bestFloor'] as int?) ?? 0;
    reverseBestCleared = (reverse['bestCleared'] as int?) ?? 0;
    reverseEndingSeen = reverse['endingSeen'] == true;
    newStockSeen = reverse['newStockSeen'] == true;
    _startFloors[Tower.reverse] = (reverse['startFloor'] as int?) ?? 1;
    final endless =
        (json['endless'] as Map?)?.cast<String, Object?>() ?? const {};
    endlessBestFloor = (endless['bestFloor'] as int?) ?? 0;
    endlessBestCleared = (endless['bestCleared'] as int?) ?? 0;
    _startFloors[Tower.endless] = (endless['startFloor'] as int?) ?? 1;
    _tower = Tower.values.asNameMap()[json['tower']] ?? Tower.front;
    _discovered
      ..clear()
      ..addAll(blocks.map((b) => b.type));
    for (final name in (json['discovered'] as List? ?? const [])) {
      if (types[name] case final t?) _discovered.add(t);
    }
    _fragments.clear();
    final balances = json['fragments'] as Map?;
    for (final rarity in Rarity.values) {
      final v = balances?[rarity.name];
      if (v is int && v > 0) _fragments[rarity] = v;
    }
    inventory
      ..clear()
      ..addAll(blocks);
    // Older saves have no favorites.
    final owned = cardKinds.toSet();
    _favorites.clear();
    for (final e in (json['favorites'] as List? ?? const []).cast<Map>()) {
      if (types[e['type']] case final t?) {
        final card = (type: t, level: (e['level'] as int?) ?? 0);
        if (owned.contains(card)) _favorites.add(card);
      }
    }
    files
      ..clear()
      ..addAll(loadedFiles);
    final maxId = blocks.fold(0, (m, b) => math.max(m, b.id));
    _nextId = math.max((json['nextBlockId'] as int?) ?? 0, maxId + 1);

    final ram = (json['ram'] as List? ?? const []).cast<int?>();
    _selectedProgram = null;
    for (final index in ram) {
      if (index == null || index < 0 || index >= files.length) continue;
      _selectedProgram = files[index];
      if (runFiles.isNotEmpty) break;
      _selectedProgram = null;
    }
    notifyListeners();
  }

  /// Starts over with a brand-new game (for testing).
  void reset() => restore(GameState().toJson());

  /// Records a finished run that started on [startFloor] and ended on
  /// [floorReached] with every floor up to [floorsCleared] cleared (by
  /// default all floors below [floorReached]). Pays gold for the floors
  /// cleared in this run (doubled with [doubleGold]), and metal (chips) when a boss beaten in this run
  /// drops some ([bossMetalDropChance] per boss).
  RunReward recordRun(
    int floorReached, {
    int startFloor = 1,
    int? floorsCleared,
    Tower tower = Tower.front,
  }) {
    final cleared = floorsCleared ?? floorReached - 1;
    final reward = goldForRun(startFloor, cleared, tower) * goldFactor;
    gold += reward;
    final chips = rollBossDrops(startFloor, cleared, tower);
    final drops = rollChipDrops(startFloor, cleared, tower);
    switch (tower) {
      case Tower.front:
        bestFloor = math.max(bestFloor, floorReached);
        bestCleared = math.max(bestCleared, cleared);
      case Tower.reverse:
        reverseBestFloor = math.max(reverseBestFloor, floorReached);
        reverseBestCleared = math.max(reverseBestCleared, cleared);
      case Tower.endless:
        endlessBestFloor = math.max(endlessBestFloor, floorReached);
        endlessBestCleared = math.max(endlessBestCleared, cleared);
    }
    notifyListeners();
    return (gold: reward, chips: chips, drops: drops);
  }

  /// Rolls a chip drop for every floor cleared in a run that started on
  /// [startFloor] and fully cleared every floor up to [floorsCleared]
  /// ([chipDropChanceFor], rarity by [chipDropRatesFor]), and adds the
  /// chips to the inventory. Returns them in the order they dropped.
  List<BlockType> rollChipDrops(
    int startFloor,
    int floorsCleared, [
    Tower tower = Tower.front,
  ]) {
    final drops = <BlockType>[];
    final rates = GachaKind._normalize(chipDropRatesFor(tower));
    for (var f = math.max(1, startFloor); f <= floorsCleared; f++) {
      final chance = chipDropChanceFor(rankForFloor(f), tower);
      if (_random.nextDouble() >= chance) continue;
      final t = _rollBlock(
        rates,
        expansion: tower != Tower.front && expansionUnlocked,
      );
      _addOwned(t);
      drops.add(t);
    }
    return drops;
  }

  /// Rolls a metal drop for every boss beaten in a run that started on
  /// [startFloor] and fully cleared every floor up to [floorsCleared], and
  /// adds what dropped to [chips]. Returns the metal earned.
  int rollBossDrops(
    int startFloor,
    int floorsCleared, [
    Tower tower = Tower.front,
  ]) {
    var earned = 0;
    for (var f = math.max(1, startFloor); f <= floorsCleared; f++) {
      if (rankForFloor(f) == EnemyRank.normal) continue;
      if (_random.nextDouble() < metalDropChanceFor(tower))
        earned += bossMetalDrop;
    }
    chips += earned;
    return earned;
  }

  /// Pays a run's gold a second time (報酬2倍 after an ad, or by
  /// itself with ad removal). Chips are not doubled. The result screen allows it once per
  /// run. Returns the extra gold.
  int claimDoubleReward(RunReward reward) {
    gold += reward.gold;
    notifyListeners();
    return reward.gold;
  }

  // ---- daily / weekly ad limits (reset at 0:00 JST, Monday for weeks) --------

  int get _today => jstDayKey(clock());
  int get _thisWeek => jstWeekKey(clock());

  /// Free 1-pulls from ads left today.
  int get adSinglePullsLeft =>
      adSinglePullsPerDay - (_adSingleDay == _today ? _adSingleUsed : 0);

  /// Free 10-pulls from ads left this week.
  int get adTenPullsLeft =>
      adTenPullsPerWeek - (_adTenWeek == _thisWeek ? _adTenUsed : 0);

  /// Free ad pulls of [count] (1 or 10) left in the current day or week.
  int adPullsLeft(int count) =>
      count >= 10 ? adTenPullsLeft : adSinglePullsLeft;

  void _useAdPull(int count) {
    if (count >= 10) {
      if (_adTenWeek != _thisWeek) _adTenUsed = 0;
      _adTenWeek = _thisWeek;
      _adTenUsed++;
    } else {
      if (_adSingleDay != _today) _adSingleUsed = 0;
      _adSingleDay = _today;
      _adSingleUsed++;
    }
  }

  /// Whether today's daily bonus can still be claimed.
  bool get dailyBonusAvailable => _dailyBonusDay != _today;

  /// Pays the daily bonus (after an ad, or free with ad removal). Returns
  /// false if it was already claimed today.
  bool claimDailyBonus() {
    if (!dailyBonusAvailable) return false;
    _dailyBonusDay = _today;
    gold += dailyBonus;
    notifyListeners();
    return true;
  }

  void setLanguage(AppLanguage value) {
    if (languageChoice == value) return;
    languageChoice = value;
    appLanguage = value;
    notifyListeners();
  }

  void setDesign(DesignTheme value) {
    if (design == value) return;
    design = value;
    notifyListeners();
  }

  void setAccent(AccentChoice value) {
    if (accent == value) return;
    accent = value;
    notifyListeners();
  }

  void setChipDetailsOpen(bool value) {
    if (chipDetailsOpen == value) return;
    chipDetailsOpen = value;
    notifyListeners();
  }

  void setBoostTotalsOn(bool value) {
    if (boostTotalsOn == value) return;
    boostTotalsOn = value;
    notifyListeners();
  }

  void setListSort(BlockSort value) {
    if (listSort == value) return;
    listSort = value;
    notifyListeners();
  }

  void setEditorSort(BlockSort value) {
    if (editorSort == value) return;
    editorSort = value;
    notifyListeners();
  }

  void setBgmOn(bool value) {
    if (bgmOn == value) return;
    bgmOn = value;
    notifyListeners();
  }

  void setSeOn(bool value) {
    if (seOn == value) return;
    seOn = value;
    notifyListeners();
  }

  void setBgmVolume(double value) {
    value = value.clamp(0, 1);
    if (bgmVolume == value) return;
    bgmVolume = value;
    notifyListeners();
  }

  void setSeVolume(double value) {
    value = value.clamp(0, 1);
    if (seVolume == value) return;
    seVolume = value;
    notifyListeners();
  }

  void setAdsRemoved(bool value) {
    if (adsRemoved == value) return;
    adsRemoved = value;
    notifyListeners();
  }

  void setDoubleGold(bool value) {
    if (doubleGold == value) return;
    doubleGold = value;
    notifyListeners();
  }

  // ---- data transfer state ----------------------------------------------------

  /// Why an upload cannot start now, or null. One upload per day (JST).
  String? transferUploadError() => _lastTransferDay == _today
      ? tr(
          '引き継ぎは1日1回までです。明日以降にお試しください',
          'You can transfer once a day. Please try again tomorrow',
        )
      : null;

  /// Locks this device on the transfer screen with [id] after an upload.
  void beginTransfer(String id) {
    pendingTransferId = id;
    _lastTransferDay = _today;
    notifyListeners();
  }

  /// Unlocks this device (the transfer was called off).
  void cancelTransfer() {
    pendingTransferId = null;
    notifyListeners();
  }

  /// Another device took the data: start over with a new game here.
  void finishTransferAway() {
    final keepAdsRemoved = adsRemoved, keepDoubleGold = doubleGold;
    final lastDay = _lastTransferDay;
    restore(GameState().toJson());
    adsRemoved = keepAdsRemoved;
    doubleGold = keepDoubleGold;
    _lastTransferDay = lastDay;
    pendingTransferId = null;
    notifyListeners();
  }

  /// Whether ID entry is locked after too many wrong IDs.
  bool get transferInputLocked {
    final until = transferLockedUntil;
    return until != null && clock().isBefore(until);
  }

  /// Counts a wrong ID. Five in a row lock entry for an hour.
  void recordTransferFailure() {
    transferFailures++;
    if (transferFailures >= 5) {
      transferFailures = 0;
      transferLockedUntil = clock().add(const Duration(hours: 1));
    }
    notifyListeners();
  }

  /// Replaces this game with data from another device. Purchases stay as
  /// this device's store says (spec 5.5).
  void restoreFromTransfer(Map<String, Object?> json) {
    final keepAdsRemoved = adsRemoved, keepDoubleGold = doubleGold;
    final lastDay = _lastTransferDay;
    restore(json);
    adsRemoved = keepAdsRemoved;
    doubleGold = keepDoubleGold;
    _lastTransferDay = lastDay;
    pendingTransferId = null;
    transferFailures = 0;
    transferLockedUntil = null;
    notifyListeners();
  }

  // ---- data mining (gacha) ------------------------------------------------

  /// Whether [kind] is open yet.
  bool isGachaUnlocked(GachaKind kind) => kind == GachaKind.ultimate
      ? expansionUnlocked
      : bestFloor >= kind.unlockFloor;

  /// How [kind] opens, for a gacha that is still locked.
  String gachaLockedText(GachaKind kind) => kind == GachaKind.ultimate
      ? tr(
          '${kind.label}ガチャは裏に初めて潜ると解放されます',
          'The ${kind.label} Gacha unlocks after your first dive into Reverse',
        )
      : tr(
          '${kind.label}ガチャは${floorLabel(kind.unlockFloor)}到達で解放されます',
          'The ${kind.label} Gacha unlocks when you reach ${floorLabel(kind.unlockFloor)}',
        );

  /// Why [count] pulls of [kind] cannot be paid with [currency], or null.
  String? mineError(
    int count, {
    GachaKind kind = GachaKind.normal,
    GachaCurrency currency = GachaCurrency.gold,
  }) {
    if (!isGachaUnlocked(kind)) return gachaLockedText(kind);
    if (!kind.currencies.contains(currency)) {
      return switch (currency) {
        GachaCurrency.ad => tr(
          '${kind.label}ガチャは広告では回せません',
          'The ${kind.label} Gacha cannot be pulled with ads',
        ),
        GachaCurrency.chip => tr(
          '${kind.label}ガチャはメタルでは回せません',
          'The ${kind.label} Gacha cannot be pulled with metal',
        ),
        GachaCurrency.gold => tr(
          '${kind.label}ガチャはゴールドでは回せません',
          'The ${kind.label} Gacha cannot be pulled with gold',
        ),
      };
    }
    final price = kind.price(count, currency);
    return switch (currency) {
      GachaCurrency.gold when gold < price => tr(
        'ゴールドが足りません',
        'Not enough gold',
      ),
      GachaCurrency.chip when chips < price => tr(
        'メタルが足りません',
        'Not enough metal',
      ),
      GachaCurrency.ad when adPullsLeft(count) <= 0 =>
        count >= 10
            ? tr('広告の10連は今週の分を使い切りました', 'No ad 10-pulls left this week')
            : tr('広告の1回は今日の分を使い切りました', 'No ad pulls left today'),
      _ => null,
    };
  }

  /// Pays for [count] pulls of [kind] and adds the blocks. Returns null if
  /// the gacha is locked or the player cannot afford it. A 10-pull holds at
  /// least one block of [GachaKind.tenGuarantee] or higher.
  List<BlockType>? mine(
    int count, {
    GachaKind kind = GachaKind.normal,
    GachaCurrency currency = GachaCurrency.gold,
  }) {
    if (mineError(count, kind: kind, currency: currency) != null) return null;
    final price = kind.price(count, currency);
    switch (currency) {
      case GachaCurrency.gold:
        gold -= price;
      case GachaCurrency.chip:
        chips -= price;
      case GachaCurrency.ad:
        _useAdPull(count);
    }
    final expansion = kind == GachaKind.ultimate;
    final got = [
      for (var i = 0; i < count; i++)
        _rollBlock(kind.effectiveRates, expansion: expansion),
    ];
    if (count >= 10 &&
        !got.any((t) => rarityOf(t).index >= kind.tenGuarantee.index)) {
      got[got.length - 1] = _rollBlock(
        kind.guaranteeRates,
        expansion: expansion,
      );
    }
    for (final t in got) {
      _addOwned(t);
    }
    notifyListeners();
    return got;
  }

  /// Drop rate of each rarity in the normal gacha, as a fraction.
  static Map<Rarity, double> get effectiveRates =>
      GachaKind.normal.effectiveRates;

  /// A random block by [rates]. The 50 new chips are only in the draw with
  /// [expansion].
  BlockType _rollBlock(Map<Rarity, double> rates, {bool expansion = false}) {
    var roll = _random.nextDouble();
    var rarity = rates.keys.last;
    for (final e in rates.entries) {
      if (roll < e.value) {
        rarity = e.key;
        break;
      }
      roll -= e.value;
    }
    final pool = BlockType.values
        .where((t) => rarityOf(t) == rarity && (expansion || !t.expansion))
        .toList();
    return pool[_random.nextInt(pool.length)];
  }

  // ---- parts shop and fitting -------------------------------------------------

  /// Why [spec] cannot be bought, or null.
  String? buyPartError(PartSpec spec) {
    if (spec.expansion && !expansionUnlocked) return _notInStock;
    if (isPartSoldOut(spec)) return tr('購入済みです', 'Already bought');
    return gold < spec.price ? tr('ゴールドが足りません', 'Not enough gold') : null;
  }

  /// Whether [spec] is a CPU or power supply the player already owns. Those
  /// are sold once per model.
  bool isPartSoldOut(PartSpec spec) =>
      spec.soldOnce && rig.owned.any((p) => p.spec.id == spec.id);

  /// Buys one [spec]; it goes to the spare parts, not onto the HARD.
  String? buyPart(PartSpec spec) {
    final error = buyPartError(spec);
    if (error != null) return error;
    gold -= spec.price;
    rig.add(spec);
    notifyListeners();
    return null;
  }

  static String get _notInStock => tr('まだ入荷していません', 'Not in stock yet');

  /// The HARD level on sale, or null. The one with the GPU slot comes in
  /// with the new stock.
  BoardLevel? get nextBoard {
    final next = rig.nextBoard;
    return next != null && next.gpuSlots > 0 && !expansionUnlocked
        ? null
        : next;
  }

  /// Why the HARD cannot be upgraded, or null.
  String? upgradeBoardError() {
    final next = nextBoard;
    if (next == null) return tr('最大レベルです', 'Already at max level');
    if (gold < next.price) return tr('ゴールドが足りません', 'Not enough gold');
    return null;
  }

  String? upgradeBoard() {
    final error = upgradeBoardError();
    if (error != null) return error;
    gold -= nextBoard!.price;
    rig.boardIndex++;
    notifyListeners();
    return null;
  }

  /// Fits a spare part, swapping out [replacing] if given.
  String? fitPart(OwnedPart p, {OwnedPart? replacing}) {
    final error = rig.fit(p, replacing: replacing);
    if (error != null) return error;
    _checkCapacity();
    notifyListeners();
    return null;
  }

  void _checkCapacity() {
    if (_selectedProgram != null && runFiles.isEmpty) _selectedProgram = null;
  }

  String? swapFitted(OwnedPart a, OwnedPart b) {
    final error = rig.swapFitted(a, b);
    if (error != null) return error;
    notifyListeners();
    return null;
  }

  String? removePart(OwnedPart p) {
    final error = rig.remove(p);
    if (error != null) return error;
    _checkCapacity();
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

  /// The game state, or null outside a [GameScope] (debug screens).
  static GameState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameScope>()?.notifier;
}
