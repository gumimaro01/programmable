import '../battle/hardware.dart';
import '../l10n/l10n.dart';

/// Hardware part kinds that fit into the HARD (motherboard).
enum PartKind {
  cpu('CPU'),
  ram('RAM'),
  ssd('SSD'),
  psu('電源'),
  gpu('GPU');

  const PartKind(this._label);
  final String _label;
  String get label => trData(_label);
}

/// A part model sold in the shop. [value] is the CPU speed, RAM GB, the SSD
/// block count, the power supply's available power (W) or the GPU's attack
/// multiplier depending on [kind].
///
/// [power] is the power (W) the part uses. Faster or bigger parts use more.
/// A power supply uses none: it provides the budget the other parts share.
///
/// Prices, power and values are PLACEHOLDERS except the initial parts' values
/// and power (spec: RAM 4GB 30W, SSD 4 blocks 20W, 100W power supply; the
/// starter CPU is the 0.8x 20W VORTEX Mrk-1). The power numbers are the old hard costs x10.
class PartSpec {
  const PartSpec({
    required this.id,
    required this.kind,
    required this.value,
    required this.power,
    required this.price,
    this.role,
    this.expansion = false,
  });

  final String id;
  final PartKind kind;
  final double value;

  /// Power used, in W. 0 for a power supply.
  final int power;
  final int price;

  /// Short role tag shown in the shop (省電力, 高効率, 最上位), or null for
  /// parts on the normal curve.
  final String? role;

  /// Comes into the shop after the first dive into 裏.
  final bool expansion;

  int get grade => switch (kind) {
    PartKind.cpu =>
      value < 1.2
          ? 0
          : value < 2
          ? 1
          : value < 3
          ? 2
          : 3,
    PartKind.ram =>
      value < 4
          ? 0
          : value < 8
          ? 1
          : value < 16
          ? 2
          : 3,
    PartKind.ssd =>
      value < 5
          ? 0
          : value < 9
          ? 1
          : value < 14
          ? 2
          : 3,
    PartKind.psu =>
      value < 200
          ? 0
          : value < 400
          ? 1
          : value < 800
          ? 2
          : 3,
    PartKind.gpu =>
      value < 1.4
          ? 0
          : value < 1.6
          ? 1
          : value < 1.8
          ? 2
          : 3,
  };

  String get model {
    final series = switch (kind) {
      PartKind.cpu => 'VORTEX',
      PartKind.ram => 'NEXUS',
      PartKind.ssd => 'PHANTOM',
      PartKind.psu => 'TITAN',
      PartKind.gpu => 'AURORA',
    };
    return '$series Mrk-$generation';
  }

  /// Place of this model in its family, from 1 (the weakest).
  int get generation =>
      1 + shopParts.where((p) => p.kind == kind && p.value < value).length;

  /// CPUs, power supplies and GPUs take one slot, so each model is sold once:
  /// owning one means it is bought (購入済み).
  bool get soldOnce => switch (kind) {
    PartKind.cpu || PartKind.psu || PartKind.gpu => true,
    PartKind.ram || PartKind.ssd => false,
  };

  String get label => switch (kind) {
    PartKind.cpu => 'CPU ${value.toStringAsFixed(1)}x',
    PartKind.ram => 'RAM ${_n(value)}GB',
    PartKind.ssd => tr('SSD ${_n(value)}チップ', 'SSD ${_n(value)} chips'),
    PartKind.psu => tr('電源 ${_n(value)}W', 'PSU ${_n(value)}W'),
    PartKind.gpu => 'GPU $_attack',
  };

  /// Shop title: the label plus the role tag, if any.
  String get title =>
      role == null ? label : tr('$label（$role）', '$label (${trData(role!)})');

  String get detail => switch (kind) {
    PartKind.cpu => tr(
      '処理速度 ${value.toStringAsFixed(1)}x',
      'Speed ${value.toStringAsFixed(1)}x',
    ),
    PartKind.ram => tr('RAM容量 +${_n(value)}GB', 'RAM +${_n(value)}GB'),
    PartKind.ssd => tr('チップ容量 +${_n(value)}チップ', 'Chip slots +${_n(value)}'),
    PartKind.psu => tr('利用可能電力 ${_n(value)}W', 'Power ${_n(value)}W'),
    PartKind.gpu => _attack,
  };

  /// What a GPU does, e.g. "攻撃力×1.2".
  String get _attack {
    final times = value.toStringAsFixed(1);
    return tr('攻撃力×$times', 'Attack ×$times');
  }

  /// Power line shown in the shop and on the customize screen.
  String get powerText => kind == PartKind.psu
      ? tr('供給 ${_n(value)}W', 'Supply ${_n(value)}W')
      : tr('消費 ${power}W', 'Draw ${power}W');
}

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

const cpu10 = PartSpec(
  id: 'cpu_1_0',
  kind: PartKind.cpu,
  value: 1.0,
  power: 30,
  price: 1000,
);

/// The starter CPU (VORTEX Mrk-1): the slowest model, sold as 省電力.
const cpu08 = PartSpec(
  id: 'cpu_0_8',
  kind: PartKind.cpu,
  value: 0.8,
  power: 20,
  price: 500,
  role: '省電力',
);
const ram4 = PartSpec(
  id: 'ram_4',
  kind: PartKind.ram,
  value: 4,
  power: 30,
  price: 3000,
);
const psu100 = PartSpec(
  id: 'psu_100',
  kind: PartKind.psu,
  value: 100,
  power: 0,
  price: 0,
);
const ssd4 = PartSpec(
  id: 'ssd_4',
  kind: PartKind.ssd,
  value: 4,
  power: 20,
  price: 1500,
);

/// Every catalog part, by id. Saved parts are matched against this so that
/// rebalanced prices or values apply to parts the player already owns.
final Map<String, PartSpec> partCatalog = {for (final s in shopParts) s.id: s};

/// Parts sold in the shop, in display order. PLACEHOLDER numbers.
///
/// Each kind has 10 models (counting the starter parts), and RAM, SSD, power
/// supplies and GPUs get 5 more each with the new stock. Most follow one
/// curve of value against power; the others have a role:
/// - 省電力: weak but uses 10-20W, to leave power for other parts.
/// - 高効率: more value for the same power, at a much higher price.
/// - 最上位: the strongest model, for the last HARD levels.
const shopParts = <PartSpec>[
  cpu10,
  cpu08,
  PartSpec(
    id: 'cpu_1_2',
    kind: PartKind.cpu,
    value: 1.2,
    power: 40,
    price: 1500,
  ),
  PartSpec(
    id: 'cpu_1_5',
    kind: PartKind.cpu,
    value: 1.5,
    power: 50,
    price: 4000,
  ),
  PartSpec(
    id: 'cpu_1_8',
    kind: PartKind.cpu,
    value: 1.8,
    power: 60,
    price: 8000,
  ),
  PartSpec(
    id: 'cpu_2_0',
    kind: PartKind.cpu,
    value: 2.0,
    power: 70,
    price: 15000,
  ),
  PartSpec(
    id: 'cpu_2_2',
    kind: PartKind.cpu,
    value: 2.2,
    power: 70,
    price: 25000,
    role: '高効率',
  ),
  PartSpec(
    id: 'cpu_2_5',
    kind: PartKind.cpu,
    value: 2.5,
    power: 90,
    price: 30000,
  ),
  PartSpec(
    id: 'cpu_3_0',
    kind: PartKind.cpu,
    value: 3.0,
    power: 110,
    price: 60000,
  ),
  PartSpec(
    id: 'cpu_3_5',
    kind: PartKind.cpu,
    value: 3.5,
    power: 130,
    price: 120000,
    role: '最上位',
  ),
  PartSpec(
    id: 'ram_1',
    kind: PartKind.ram,
    value: 1,
    power: 10,
    price: 300,
    role: '省電力',
  ),
  PartSpec(id: 'ram_2', kind: PartKind.ram, value: 2, power: 20, price: 1500),
  PartSpec(
    id: 'ram_3',
    kind: PartKind.ram,
    value: 3,
    power: 20,
    price: 2500,
    role: '高効率',
  ),
  ram4,
  PartSpec(id: 'ram_6', kind: PartKind.ram, value: 6, power: 40, price: 6000),
  PartSpec(id: 'ram_8', kind: PartKind.ram, value: 8, power: 50, price: 10000),
  PartSpec(
    id: 'ram_10',
    kind: PartKind.ram,
    value: 10,
    power: 50,
    price: 15000,
    role: '高効率',
  ),
  PartSpec(
    id: 'ram_12',
    kind: PartKind.ram,
    value: 12,
    power: 70,
    price: 20000,
  ),
  PartSpec(
    id: 'ram_16',
    kind: PartKind.ram,
    value: 16,
    power: 90,
    price: 40000,
  ),
  PartSpec(
    id: 'ram_24',
    kind: PartKind.ram,
    value: 24,
    power: 120,
    price: 100000,
    role: '最上位',
  ),
  PartSpec(
    id: 'ssd_2',
    kind: PartKind.ssd,
    value: 2,
    power: 10,
    price: 300,
    role: '省電力',
  ),
  ssd4,
  PartSpec(
    id: 'ssd_5',
    kind: PartKind.ssd,
    value: 5,
    power: 20,
    price: 1800,
    role: '高効率',
  ),
  PartSpec(id: 'ssd_6', kind: PartKind.ssd, value: 6, power: 30, price: 3000),
  PartSpec(id: 'ssd_8', kind: PartKind.ssd, value: 8, power: 40, price: 5000),
  PartSpec(
    id: 'ssd_9',
    kind: PartKind.ssd,
    value: 9,
    power: 40,
    price: 8000,
    role: '高効率',
  ),
  PartSpec(
    id: 'ssd_10',
    kind: PartKind.ssd,
    value: 10,
    power: 50,
    price: 10000,
  ),
  PartSpec(
    id: 'ssd_12',
    kind: PartKind.ssd,
    value: 12,
    power: 60,
    price: 20000,
  ),
  PartSpec(
    id: 'ssd_14',
    kind: PartKind.ssd,
    value: 14,
    power: 70,
    price: 40000,
  ),
  PartSpec(
    id: 'ssd_16',
    kind: PartKind.ssd,
    value: 16,
    power: 80,
    price: 80000,
    role: '最上位',
  ),
  // Keep legacy IDs so existing top-tier supplies also receive 1100W.
  psu100,
  PartSpec(
    id: 'psu_140',
    kind: PartKind.psu,
    value: 140,
    power: 0,
    price: 2000,
  ),
  PartSpec(
    id: 'psu_200',
    kind: PartKind.psu,
    value: 200,
    power: 0,
    price: 5000,
  ),
  PartSpec(
    id: 'psu_280',
    kind: PartKind.psu,
    value: 280,
    power: 0,
    price: 12000,
  ),
  PartSpec(
    id: 'psu_400',
    kind: PartKind.psu,
    value: 400,
    power: 0,
    price: 20000,
  ),
  PartSpec(
    id: 'psu_500',
    kind: PartKind.psu,
    value: 500,
    power: 0,
    price: 30000,
  ),
  PartSpec(
    id: 'psu_650',
    kind: PartKind.psu,
    value: 650,
    power: 0,
    price: 45000,
  ),
  PartSpec(
    id: 'psu_800',
    kind: PartKind.psu,
    value: 800,
    power: 0,
    price: 65000,
  ),
  PartSpec(
    id: 'psu_950',
    kind: PartKind.psu,
    value: 950,
    power: 0,
    price: 90000,
  ),
  // Kept as psu_380 so saves that bought the old top model own the
  // 1100W one.
  PartSpec(
    id: 'psu_380',
    kind: PartKind.psu,
    value: 1100,
    power: 0,
    price: 120000,
    role: '最上位',
  ),
  // The new stock that comes in after the first dive into 裏. There is no
  // faster CPU: it would run more chips per frame than phones can show.
  PartSpec(
    id: 'ram_32',
    kind: PartKind.ram,
    value: 32,
    power: 150,
    price: 200000,
    expansion: true,
  ),
  PartSpec(
    id: 'ram_40',
    kind: PartKind.ram,
    value: 40,
    power: 180,
    price: 350000,
    expansion: true,
  ),
  PartSpec(
    id: 'ram_48',
    kind: PartKind.ram,
    value: 48,
    power: 210,
    price: 600000,
    expansion: true,
  ),
  PartSpec(
    id: 'ram_56',
    kind: PartKind.ram,
    value: 56,
    power: 240,
    price: 900000,
    expansion: true,
  ),
  PartSpec(
    id: 'ram_64',
    kind: PartKind.ram,
    value: 64,
    power: 270,
    price: 1400000,
    expansion: true,
  ),
  PartSpec(
    id: 'ssd_18',
    kind: PartKind.ssd,
    value: 18,
    power: 90,
    price: 150000,
    expansion: true,
  ),
  PartSpec(
    id: 'ssd_20',
    kind: PartKind.ssd,
    value: 20,
    power: 100,
    price: 250000,
    expansion: true,
  ),
  PartSpec(
    id: 'ssd_22',
    kind: PartKind.ssd,
    value: 22,
    power: 115,
    price: 400000,
    expansion: true,
  ),
  PartSpec(
    id: 'ssd_24',
    kind: PartKind.ssd,
    value: 24,
    power: 130,
    price: 650000,
    expansion: true,
  ),
  PartSpec(
    id: 'ssd_26',
    kind: PartKind.ssd,
    value: 26,
    power: 150,
    price: 1000000,
    expansion: true,
  ),
  PartSpec(
    id: 'psu_1300',
    kind: PartKind.psu,
    value: 1300,
    power: 0,
    price: 150000,
    expansion: true,
  ),
  PartSpec(
    id: 'psu_1500',
    kind: PartKind.psu,
    value: 1500,
    power: 0,
    price: 250000,
    expansion: true,
  ),
  PartSpec(
    id: 'psu_1800',
    kind: PartKind.psu,
    value: 1800,
    power: 0,
    price: 450000,
    expansion: true,
  ),
  PartSpec(
    id: 'psu_2200',
    kind: PartKind.psu,
    value: 2200,
    power: 0,
    price: 800000,
    expansion: true,
  ),
  PartSpec(
    id: 'psu_2700',
    kind: PartKind.psu,
    value: 2700,
    power: 0,
    price: 1400000,
    expansion: true,
  ),
  PartSpec(
    id: 'gpu_1_2',
    kind: PartKind.gpu,
    value: 1.2,
    power: 150,
    price: 300000,
    expansion: true,
  ),
  PartSpec(
    id: 'gpu_1_4',
    kind: PartKind.gpu,
    value: 1.4,
    power: 200,
    price: 600000,
    expansion: true,
  ),
  PartSpec(
    id: 'gpu_1_6',
    kind: PartKind.gpu,
    value: 1.6,
    power: 260,
    price: 1200000,
    expansion: true,
  ),
  PartSpec(
    id: 'gpu_1_8',
    kind: PartKind.gpu,
    value: 1.8,
    power: 320,
    price: 2500000,
    expansion: true,
  ),
  PartSpec(
    id: 'gpu_2_0',
    kind: PartKind.gpu,
    value: 2.0,
    power: 400,
    price: 5000000,
    expansion: true,
  ),
];

/// Power supply given to an old save (made before power supplies existed)
/// with HARD at [boardIndex]: capacity meets or exceeds that level's old
/// cost limit, so the saved build stays legal.
const legacyPsuIds = ['psu_100', 'psu_140', 'psu_200', 'psu_280', 'psu_380'];

/// HARD (motherboard) levels: how many parts of each kind fit. HARD only adds
/// slots; the power budget comes from the power supply. PLACEHOLDERS.
class BoardLevel {
  const BoardLevel({
    required this.level,
    required this.ramSlots,
    required this.ssdSlots,
    required this.price,
    this.gpuSlots = 0,
  });

  final int level;
  final int gpuSlots;
  final int ramSlots;
  final int ssdSlots;

  /// Price to upgrade to this level.
  final int price;

  int slotsFor(PartKind k) => switch (k) {
    PartKind.cpu => 1,
    PartKind.ram => ramSlots,
    PartKind.ssd => ssdSlots,
    PartKind.psu => 1,
    PartKind.gpu => gpuSlots,
  };
}

const boardLevels = <BoardLevel>[
  BoardLevel(level: 1, ramSlots: 2, ssdSlots: 1, price: 0),
  BoardLevel(level: 2, ramSlots: 3, ssdSlots: 2, price: 3000),
  BoardLevel(level: 3, ramSlots: 4, ssdSlots: 2, price: 8000),
  BoardLevel(level: 4, ramSlots: 5, ssdSlots: 2, price: 20000),
  BoardLevel(level: 5, ramSlots: 6, ssdSlots: 3, price: 50000),
  BoardLevel(level: 6, ramSlots: 6, ssdSlots: 3, gpuSlots: 1, price: 500000),
];

/// One owned copy of a part.
class OwnedPart {
  const OwnedPart(this.id, this.spec);
  final int id;
  final PartSpec spec;
}

/// Owned parts and what is fitted to the HARD. Pure logic, no UI.
class Rig {
  Rig({
    List<PartSpec> fitted = const [cpu08, ram4, ssd4, psu100],
    this.boardIndex = 0,
  }) {
    for (final s in fitted) {
      _fitted.add(add(s).id);
    }
  }

  /// Builds a rig that matches an existing [Hardware] (used by tests and the
  /// debug screen). Power comes from the closest catalog part; the power
  /// supply is the biggest one, so the build is always legal.
  factory Rig.fromHardware(Hardware h) => Rig(
    fitted: [
      PartSpec(
        id: 'cpu_custom',
        kind: PartKind.cpu,
        value: h.cpuSpeed,
        power: cpu10.power,
        price: 0,
      ),
      for (final g in h.ramGb)
        PartSpec(
          id: 'ram_custom',
          kind: PartKind.ram,
          value: g,
          power: ram4.power,
          price: 0,
        ),
      PartSpec(
        id: 'ssd_custom',
        kind: PartKind.ssd,
        value: h.ssdBlocks.toDouble(),
        power: ssd4.power,
        price: 0,
      ),
      if (h.gpuPower > 1)
        PartSpec(
          id: 'gpu_custom',
          kind: PartKind.gpu,
          value: h.gpuPower,
          power: 0,
          price: 0,
        ),
      partCatalog[legacyPsuIds.last]!,
    ],
    boardIndex: h.gpuPower > 1
        ? boardLevels.length - 1
        : h.ramGb.length > boardLevels.first.ramSlots
        ? 1
        : 0,
  );

  int boardIndex;
  final List<OwnedPart> owned = [];
  final List<int> _fitted = [];
  int _nextId = 1;

  BoardLevel get board => boardLevels[boardIndex];
  BoardLevel? get nextBoard =>
      boardIndex + 1 < boardLevels.length ? boardLevels[boardIndex + 1] : null;

  OwnedPart add(PartSpec s) {
    final p = OwnedPart(_nextId++, s);
    owned.add(p);
    return p;
  }

  OwnedPart part(int id) => owned.firstWhere((p) => p.id == id);

  bool isFitted(OwnedPart p) => _fitted.contains(p.id);

  /// Fitted parts of [kind], in the order they were fitted.
  List<OwnedPart> fitted(PartKind kind) => [
    for (final id in _fitted)
      if (part(id).spec.kind == kind) part(id),
  ];

  List<OwnedPart> spare(PartKind kind) => [
    for (final p in owned)
      if (p.spec.kind == kind && !isFitted(p)) p,
  ];

  /// Power used by the fitted parts, in W.
  int get powerUsed => _fitted.fold(0, (sum, id) => sum + part(id).spec.power);

  /// Power the fitted power supply provides, in W.
  int get powerLimit => fitted(PartKind.psu).first.spec.value.round();

  Hardware get hardware => Hardware(
    cpuSpeed: fitted(PartKind.cpu).first.spec.value,
    ramGb: [for (final p in fitted(PartKind.ram)) p.spec.value],
    ssdBlocks: fitted(PartKind.ssd)
        .fold(0, (sum, p) => sum + p.spec.value.round()),
    gpuPower: fitted(PartKind.gpu).firstOrNull?.spec.value ?? 1,
  );

  /// Why [p] cannot be fitted (replacing [replacing] if given), or null.
  String? fitError(OwnedPart p, {OwnedPart? replacing}) {
    if (isFitted(p)) return tr('装着済み', 'Already fitted');
    final kind = p.spec.kind;
    if (replacing == null && fitted(kind).length >= board.slotsFor(kind)) {
      return tr('${kind.label}スロットが空いていません', 'No free ${kind.label} slot');
    }
    final used = powerUsed + p.spec.power - (replacing?.spec.power ?? 0);
    final limit = kind == PartKind.psu ? p.spec.value.round() : powerLimit;
    if (used > limit) {
      return tr(
        '電力が足りません（${used}W/${limit}W）',
        'Not enough power (${used}W/${limit}W)',
      );
    }
    return null;
  }

  /// Fits [p], swapping out [replacing] if given. Returns an error or null.
  String? fit(OwnedPart p, {OwnedPart? replacing}) {
    final error = fitError(p, replacing: replacing);
    if (error != null) return error;
    if (replacing != null) {
      final i = _fitted.indexOf(replacing.id);
      _fitted[i] = p.id;
    } else {
      _fitted.add(p.id);
    }
    return null;
  }

  /// Swaps the places of two fitted parts of the same kind (dragging one
  /// onto the other). Returns an error or null.
  String? swapFitted(OwnedPart a, OwnedPart b) {
    if (!isFitted(a) || !isFitted(b)) return tr('装着されていません', 'Not fitted');
    if (a.spec.kind != b.spec.kind) {
      return tr(
        '同じ種類のパーツとしか入れ替えられません',
        'Parts can only be swapped with the same kind',
      );
    }
    final i = _fitted.indexOf(a.id);
    final j = _fitted.indexOf(b.id);
    _fitted[i] = b.id;
    _fitted[j] = a.id;
    return null;
  }

  /// Why [p] cannot be removed, or null. Each kind but the GPU needs at least
  /// one part.
  String? removeError(OwnedPart p) {
    if (!isFitted(p)) return tr('装着されていません', 'Not fitted');
    if (p.spec.kind != PartKind.gpu && fitted(p.spec.kind).length <= 1) {
      return tr(
        '${p.spec.kind.label}は最低1つ必要です（交換はできます）',
        'At least one ${p.spec.kind.label} is needed (you can swap it)',
      );
    }
    return null;
  }

  String? remove(OwnedPart p) {
    final error = removeError(p);
    if (error != null) return error;
    _fitted.remove(p.id);
    return null;
  }

  // ---- save data ------------------------------------------------------------

  Map<String, Object?> toJson() => {
    'board': boardIndex,
    'nextId': _nextId,
    'owned': [
      for (final p in owned)
        {
          'id': p.id,
          'spec': p.spec.id,
          'kind': p.spec.kind.name,
          'value': p.spec.value,
          'power': p.spec.power,
          'price': p.spec.price,
        },
    ],
    'fitted': [..._fitted],
  };

  /// Replaces this rig with saved [json]. Parts with an unknown kind are
  /// dropped. If the result has no CPU, RAM or SSD fitted, the starter parts
  /// are fitted so the game stays playable. A save from before power
  /// supplies gets the one that matches its old HARD cost limit.
  void restore(Map<String, Object?> json) {
    owned.clear();
    _fitted.clear();
    for (final e in (json['owned'] as List? ?? const []).cast<Map>()) {
      final spec = _specFromJson(e);
      if (spec != null) owned.add(OwnedPart(e['id'] as int, spec));
    }
    final ids = {for (final p in owned) p.id};
    for (final id in (json['fitted'] as List? ?? const []).cast<int>()) {
      if (ids.contains(id) && !_fitted.contains(id)) _fitted.add(id);
    }
    boardIndex = ((json['board'] as int?) ?? 0).clamp(
      0,
      boardLevels.length - 1,
    );
    final maxId = owned.fold(0, (m, p) => p.id > m ? p.id : m);
    final savedNext = (json['nextId'] as int?) ?? 0;
    _nextId = savedNext > maxId ? savedNext : maxId + 1;
    final legacyPsu =
        partCatalog[legacyPsuIds[boardIndex.clamp(
          0,
          legacyPsuIds.length - 1,
        )]]!;
    for (final (kind, starter) in [
      (PartKind.cpu, cpu08),
      (PartKind.ram, ram4),
      (PartKind.ssd, ssd4),
      (PartKind.psu, legacyPsu),
    ]) {
      if (fitted(kind).isEmpty) _fitted.add(add(starter).id);
    }
  }

  static PartSpec? _specFromJson(Map e) {
    final known = partCatalog[e['spec']];
    if (known != null) return known;
    final kind = PartKind.values.asNameMap()[e['kind']];
    if (kind == null) return null;
    return PartSpec(
      id: e['spec'] as String? ?? 'unknown',
      kind: kind,
      value: (e['value'] as num).toDouble(),
      // Saves from before power supplies stored a hard cost (1 = 10W).
      power: (e['power'] as int?) ?? ((e['hardCost'] as int?) ?? 0) * 10,
      price: e['price'] as int,
    );
  }
}
