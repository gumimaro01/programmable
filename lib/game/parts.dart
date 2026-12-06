import '../battle/hardware.dart';

/// Hardware part kinds that fit into the HARD (motherboard).
enum PartKind {
  cpu('CPU'),
  ram('RAM'),
  ssd('SSD');

  const PartKind(this.label);
  final String label;
}

/// A part model sold in the shop. [value] is the CPU speed, RAM GB or the
/// SSD block count depending on [kind].
///
/// Prices, hard costs and values are PLACEHOLDERS except the initial three
/// parts' values and hard costs (spec: CPU 1.0x cost 3, RAM 4GB cost 3, SSD 4
/// blocks cost 2).
class PartSpec {
  const PartSpec({
    required this.id,
    required this.kind,
    required this.value,
    required this.hardCost,
    required this.price,
    this.role,
  });

  final String id;
  final PartKind kind;
  final double value;
  final int hardCost;
  final int price;

  /// Short role tag shown in the shop (省電力, 高効率, 最上位), or null for
  /// parts on the normal curve.
  final String? role;

  String get label => switch (kind) {
    PartKind.cpu => 'CPU ${value.toStringAsFixed(1)}x',
    PartKind.ram => 'RAM ${_n(value)}GB',
    PartKind.ssd => 'SSD ${_n(value)}ブロック',
  };

  /// Shop title: the label plus the role tag, if any.
  String get title => role == null ? label : '$label（$role）';

  String get detail => switch (kind) {
    PartKind.cpu => '処理速度 ${value.toStringAsFixed(1)}x',
    PartKind.ram => '1ファイルを実行。ブロックのコスト合計${_n(value)}GBまで',
    PartKind.ssd => 'ブロック容量 +${_n(value)}ブロック',
  };
}

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

const cpu10 = PartSpec(
  id: 'cpu_1_0',
  kind: PartKind.cpu,
  value: 1.0,
  hardCost: 3,
  price: 1000,
);
const ram4 = PartSpec(
  id: 'ram_4',
  kind: PartKind.ram,
  value: 4,
  hardCost: 3,
  price: 3000,
);
const ssd4 = PartSpec(
  id: 'ssd_4',
  kind: PartKind.ssd,
  value: 4,
  hardCost: 2,
  price: 1500,
);

/// Every catalog part, by id. Saved parts are matched against this so that
/// rebalanced prices or values apply to parts the player already owns.
final Map<String, PartSpec> partCatalog = {for (final s in shopParts) s.id: s};

/// Parts sold in the shop, in display order. PLACEHOLDER numbers.
///
/// Each kind has 10 models (counting the starter parts). Most follow one
/// curve of value against hard cost; the others have a role:
/// - 省電力: weak but costs 1-2, to leave hard cost for other parts.
/// - 高効率: more value for the same hard cost, at a much higher price.
/// - 最上位: the strongest model, for the last HARD levels.
const shopParts = <PartSpec>[
  cpu10,
  PartSpec(
    id: 'cpu_0_8',
    kind: PartKind.cpu,
    value: 0.8,
    hardCost: 2,
    price: 500,
    role: '省電力',
  ),
  PartSpec(
    id: 'cpu_1_2',
    kind: PartKind.cpu,
    value: 1.2,
    hardCost: 4,
    price: 1500,
  ),
  PartSpec(
    id: 'cpu_1_5',
    kind: PartKind.cpu,
    value: 1.5,
    hardCost: 5,
    price: 4000,
  ),
  PartSpec(
    id: 'cpu_1_8',
    kind: PartKind.cpu,
    value: 1.8,
    hardCost: 6,
    price: 8000,
  ),
  PartSpec(
    id: 'cpu_2_0',
    kind: PartKind.cpu,
    value: 2.0,
    hardCost: 7,
    price: 15000,
  ),
  PartSpec(
    id: 'cpu_2_2',
    kind: PartKind.cpu,
    value: 2.2,
    hardCost: 7,
    price: 25000,
    role: '高効率',
  ),
  PartSpec(
    id: 'cpu_2_5',
    kind: PartKind.cpu,
    value: 2.5,
    hardCost: 9,
    price: 30000,
  ),
  PartSpec(
    id: 'cpu_3_0',
    kind: PartKind.cpu,
    value: 3.0,
    hardCost: 11,
    price: 60000,
  ),
  PartSpec(
    id: 'cpu_3_5',
    kind: PartKind.cpu,
    value: 3.5,
    hardCost: 13,
    price: 120000,
    role: '最上位',
  ),
  PartSpec(
    id: 'ram_1',
    kind: PartKind.ram,
    value: 1,
    hardCost: 1,
    price: 300,
    role: '省電力',
  ),
  PartSpec(id: 'ram_2', kind: PartKind.ram, value: 2, hardCost: 2, price: 1500),
  PartSpec(
    id: 'ram_3',
    kind: PartKind.ram,
    value: 3,
    hardCost: 2,
    price: 4000,
    role: '高効率',
  ),
  ram4,
  PartSpec(id: 'ram_6', kind: PartKind.ram, value: 6, hardCost: 4, price: 6000),
  PartSpec(
    id: 'ram_8',
    kind: PartKind.ram,
    value: 8,
    hardCost: 5,
    price: 10000,
  ),
  PartSpec(
    id: 'ram_10',
    kind: PartKind.ram,
    value: 10,
    hardCost: 5,
    price: 25000,
    role: '高効率',
  ),
  PartSpec(
    id: 'ram_12',
    kind: PartKind.ram,
    value: 12,
    hardCost: 7,
    price: 20000,
  ),
  PartSpec(
    id: 'ram_16',
    kind: PartKind.ram,
    value: 16,
    hardCost: 9,
    price: 40000,
  ),
  PartSpec(
    id: 'ram_24',
    kind: PartKind.ram,
    value: 24,
    hardCost: 12,
    price: 100000,
    role: '最上位',
  ),
  PartSpec(
    id: 'ssd_2',
    kind: PartKind.ssd,
    value: 2,
    hardCost: 1,
    price: 300,
    role: '省電力',
  ),
  ssd4,
  PartSpec(
    id: 'ssd_5',
    kind: PartKind.ssd,
    value: 5,
    hardCost: 2,
    price: 6000,
    role: '高効率',
  ),
  PartSpec(id: 'ssd_6', kind: PartKind.ssd, value: 6, hardCost: 3, price: 2000),
  PartSpec(id: 'ssd_8', kind: PartKind.ssd, value: 8, hardCost: 4, price: 5000),
  PartSpec(
    id: 'ssd_9',
    kind: PartKind.ssd,
    value: 9,
    hardCost: 4,
    price: 15000,
    role: '高効率',
  ),
  PartSpec(
    id: 'ssd_10',
    kind: PartKind.ssd,
    value: 10,
    hardCost: 5,
    price: 10000,
  ),
  PartSpec(
    id: 'ssd_12',
    kind: PartKind.ssd,
    value: 12,
    hardCost: 6,
    price: 20000,
  ),
  PartSpec(
    id: 'ssd_14',
    kind: PartKind.ssd,
    value: 14,
    hardCost: 7,
    price: 40000,
  ),
  PartSpec(
    id: 'ssd_16',
    kind: PartKind.ssd,
    value: 16,
    hardCost: 8,
    price: 80000,
    role: '最上位',
  ),
];

/// HARD (motherboard) levels: how many parts of each kind fit and the total
/// hard cost limit. Lv1 cost limit 10 is from the spec; the rest are
/// PLACEHOLDERS.
class BoardLevel {
  const BoardLevel({
    required this.level,
    required this.costLimit,
    required this.ramSlots,
    required this.ssdSlots,
    required this.price,
  });

  final int level;
  final int costLimit;
  final int ramSlots;
  final int ssdSlots;

  /// Price to upgrade to this level.
  final int price;

  int slotsFor(PartKind k) => switch (k) {
    PartKind.cpu => 1,
    PartKind.ram => ramSlots,
    PartKind.ssd => ssdSlots,
  };
}

const boardLevels = <BoardLevel>[
  BoardLevel(level: 1, costLimit: 10, ramSlots: 2, ssdSlots: 1, price: 0),
  BoardLevel(level: 2, costLimit: 14, ramSlots: 3, ssdSlots: 2, price: 3000),
  BoardLevel(level: 3, costLimit: 20, ramSlots: 4, ssdSlots: 2, price: 8000),
  BoardLevel(level: 4, costLimit: 28, ramSlots: 5, ssdSlots: 2, price: 20000),
  BoardLevel(level: 5, costLimit: 38, ramSlots: 6, ssdSlots: 3, price: 50000),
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
    List<PartSpec> fitted = const [cpu10, ram4, ssd4],
    this.boardIndex = 0,
  }) {
    for (final s in fitted) {
      _fitted.add(add(s).id);
    }
  }

  /// Builds a rig that matches an existing [Hardware] (used by tests and the
  /// debug screen). Hard costs come from the closest catalog part.
  factory Rig.fromHardware(Hardware h) => Rig(
    fitted: [
      PartSpec(
        id: 'cpu_custom',
        kind: PartKind.cpu,
        value: h.cpuSpeed,
        hardCost: cpu10.hardCost,
        price: 0,
      ),
      for (final g in h.ramGb)
        PartSpec(
          id: 'ram_custom',
          kind: PartKind.ram,
          value: g,
          hardCost: ram4.hardCost,
          price: 0,
        ),
      PartSpec(
        id: 'ssd_custom',
        kind: PartKind.ssd,
        value: h.ssdBlocks.toDouble(),
        hardCost: ssd4.hardCost,
        price: 0,
      ),
    ],
    boardIndex: h.ramGb.length > boardLevels.first.ramSlots ? 1 : 0,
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

  int get hardCost =>
      _fitted.fold(0, (sum, id) => sum + part(id).spec.hardCost);

  Hardware get hardware => Hardware(
    cpuSpeed: fitted(PartKind.cpu).first.spec.value,
    ramGb: [for (final p in fitted(PartKind.ram)) p.spec.value],
    ssdBlocks: fitted(PartKind.ssd)
        .fold(0, (sum, p) => sum + p.spec.value.round()),
  );

  /// Why [p] cannot be fitted (replacing [replacing] if given), or null.
  String? fitError(OwnedPart p, {OwnedPart? replacing}) {
    if (isFitted(p)) return '装着済み';
    final kind = p.spec.kind;
    if (replacing == null && fitted(kind).length >= board.slotsFor(kind)) {
      return '${kind.label}スロットが空いていません';
    }
    final cost = hardCost + p.spec.hardCost - (replacing?.spec.hardCost ?? 0);
    if (cost > board.costLimit) {
      return 'コスト上限を超えます（$cost/${board.costLimit}）';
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

  /// Why [p] cannot be removed, or null. Each kind needs at least one part.
  String? removeError(OwnedPart p) {
    if (!isFitted(p)) return '装着されていません';
    if (fitted(p.spec.kind).length <= 1) {
      return '${p.spec.kind.label}は最低1つ必要です（交換はできます）';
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
          'hardCost': p.spec.hardCost,
          'price': p.spec.price,
        },
    ],
    'fitted': [..._fitted],
  };

  /// Replaces this rig with saved [json]. Parts with an unknown kind are
  /// dropped. If the result has no CPU, RAM or SSD fitted, the starter parts
  /// are fitted so the game stays playable.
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
    for (final (kind, starter) in [
      (PartKind.cpu, cpu10),
      (PartKind.ram, ram4),
      (PartKind.ssd, ssd4),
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
      hardCost: e['hardCost'] as int,
      price: e['price'] as int,
    );
  }

  /// Index of [p] among the fitted RAM sticks, or -1.
  int ramIndexOf(OwnedPart p) =>
      fitted(PartKind.ram).indexWhere((r) => r.id == p.id);
}
