import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// Sort orders for the owned blocks (code list and program editor).
enum BlockSort {
  standard('入手順（標準）', 'Order acquired (default)'),
  rarityDesc('レア度が高い順', 'Rarity: high to low'),
  rarityAsc('レア度が低い順', 'Rarity: low to high'),
  costAsc('コストが小さい順', 'Cost: low to high'),
  costDesc('コストが大きい順', 'Cost: high to low'),
  countDesc('所持数が多い順', 'Most owned'),
  levelDesc('強化値が高い順', 'Level: high to low'),
  name('名前順', 'Name');

  const BlockSort(this._ja, this._en);
  final String _ja, _en;
  String get label => tr(_ja, _en);
}

/// Filter and sort of the owned blocks. Empty sets mean "every category"
/// and "every rarity".
@immutable
class BlockQuery {
  const BlockQuery({
    this.categories = const {},
    this.rarities = const {},
    this.freeOnly = false,
    this.sort = BlockSort.standard,
  });

  final Set<BlockCategory> categories;
  final Set<Rarity> rarities;

  /// Only cards with a copy not used by any file.
  final bool freeOnly;
  final BlockSort sort;

  /// How many filter conditions are on (shown on the フィルタ button).
  int get activeFilters =>
      categories.length + rarities.length + (freeOnly ? 1 : 0);

  BlockQuery copyWith({
    Set<BlockCategory>? categories,
    Set<Rarity>? rarities,
    bool? freeOnly,
    BlockSort? sort,
  }) => BlockQuery(
    categories: categories ?? this.categories,
    rarities: rarities ?? this.rarities,
    freeOnly: freeOnly ?? this.freeOnly,
    sort: sort ?? this.sort,
  );

  /// The query with every filter off and the same sort.
  BlockQuery cleared() => BlockQuery(sort: sort);

  /// With [file] (the program being edited), a card is free when a copy
  /// can still go into that file; otherwise when a copy is in no file.
  bool matches(GameState game, CardKind c, {SavedFile? file}) =>
      (categories.isEmpty || categories.contains(c.type.category)) &&
      (rarities.isEmpty || rarities.contains(rarityOf(c.type))) &&
      (!freeOnly ||
          (file == null
                  ? game.freeCountAt(c.type, c.level)
                  : game.placeableCount(file, c.type, level: c.level)) >
              0);

  /// [game]'s cards (each block and fusion level once), filtered and sorted.
  List<CardKind> apply(GameState game, {SavedFile? file}) {
    final base = game.cardKinds; // oldest owned first
    final order = {for (var i = 0; i < base.length; i++) base[i]: i};
    int standard(CardKind a, CardKind b) => order[a]!.compareTo(order[b]!);
    int rarity(CardKind c) => rarityOf(c.type).index;
    final cmp = switch (sort) {
      BlockSort.standard => standard,
      BlockSort.rarityDesc => (CardKind a, CardKind b) => rarity(
        b,
      ).compareTo(rarity(a)),
      BlockSort.rarityAsc => (CardKind a, CardKind b) => rarity(
        a,
      ).compareTo(rarity(b)),
      BlockSort.costAsc => (CardKind a, CardKind b) => a.type.costGb.compareTo(
        b.type.costGb,
      ),
      BlockSort.costDesc => (CardKind a, CardKind b) => b.type.costGb.compareTo(
        a.type.costGb,
      ),
      BlockSort.countDesc =>
        (CardKind a, CardKind b) => game
            .ownedCountAt(b.type, b.level)
            .compareTo(game.ownedCountAt(a.type, a.level)),
      BlockSort.levelDesc => (CardKind a, CardKind b) => b.level.compareTo(
        a.level,
      ),
      BlockSort.name => (CardKind a, CardKind b) => blockName(
        a.type,
        a.level,
      ).compareTo(blockName(b.type, b.level)),
    };
    return [
      for (final c in base)
        if (matches(game, c, file: file)) c,
    ]..sort((a, b) {
      final r = cmp(a, b);
      return r != 0 ? r : standard(a, b);
    });
  }
}

/// The 「フィルタ」 and 「並び替え」 buttons. Each opens a bottom sheet;
/// changes apply right away.
class BlockQueryBar extends StatelessWidget {
  const BlockQueryBar({
    super.key,
    required this.query,
    required this.onChanged,
    this.compact = false,
  });

  final BlockQuery query;
  final ValueChanged<BlockQuery> onChanged;

  /// Smaller buttons, for the program editor's owned-block panel.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = query.activeFilters;
    final style = OutlinedButton.styleFrom(
      visualDensity: compact ? VisualDensity.compact : null,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: const TextStyle(fontFamily: appFont, fontSize: Fs.body),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          key: const Key('block-filter'),
          style: n > 0
              ? style.copyWith(
                  side: WidgetStatePropertyAll(
                    BorderSide(color: p.accent, width: p.border),
                  ),
                )
              : style,
          icon: const Icon(Icons.filter_list, size: 18),
          label: Text(
            n > 0 ? tr('フィルタ($n)', 'Filter ($n)') : tr('フィルタ', 'Filter'),
          ),
          onPressed: () => _openFilter(context),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          key: const Key('block-sort'),
          style: style,
          icon: const Icon(Icons.sort, size: 18),
          label: Text(tr('並び替え', 'Sort')),
          onPressed: () => _openSort(context),
        ),
      ],
    );
  }

  Future<void> _openSort(BuildContext context) async {
    final picked = await showModalBottomSheet<BlockSort>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => CurveSafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetTitle(tr('並び替え', 'Sort')),
              for (final s in BlockSort.values)
                ListTile(
                  key: Key('sort-${s.name}'),
                  title: Text(s.label),
                  trailing: s == query.sort
                      ? Icon(Icons.check, color: ctx.pal.accent)
                      : null,
                  onTap: () => Navigator.pop(ctx, s),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) onChanged(query.copyWith(sort: picked));
  }

  Future<void> _openFilter(BuildContext context) {
    var q = query;
    final hasSecret = GameScope.of(context).inventory.any((b) => b.type.secret);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void set(BlockQuery next) {
            setSheet(() => q = next);
            onChanged(next);
          }

          Set<T> toggle<T>(Set<T> s, T v) =>
              s.contains(v) ? ({...s}..remove(v)) : {...s, v};
          return CurveSafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SheetTitle(tr('フィルタ', 'Filter'), inset: 0),
                      ),
                      TextButton(
                        key: const Key('filter-clear'),
                        onPressed: q.activeFilters == 0
                            ? null
                            : () => set(q.cleared()),
                        child: Text(tr('クリア', 'Clear')),
                      ),
                    ],
                  ),
                  _SectionLabel(tr('種類', 'Type')),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in BlockCategory.values)
                        _Toggle(
                          key: Key('filter-cat-${c.name}'),
                          label: c.label,
                          on: q.categories.contains(c),
                          onTap: () => set(
                            q.copyWith(categories: toggle(q.categories, c)),
                          ),
                        ),
                    ],
                  ),
                  _SectionLabel(tr('レア度', 'Rarity')),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r
                          in hasSecret ? Rarity.values : Rarity.publicTiers)
                        _Toggle(
                          key: Key('filter-rarity-${r.name}'),
                          label: r.label,
                          on: q.rarities.contains(r),
                          onTap: () =>
                              set(q.copyWith(rarities: toggle(q.rarities, r))),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    key: const Key('filter-free'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr('空きがあるものだけ', 'Only with free copies')),
                    value: q.freeOnly,
                    onChanged: (v) => set(q.copyWith(freeOnly: v)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.text, {this.inset = 20});
  final String text;
  final double inset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(inset, 0, inset, 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: Fs.title, fontWeight: FontWeight.bold),
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 6),
    child: Text(
      text,
      style: TextStyle(fontSize: Fs.body, color: context.pal.muted),
    ),
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(fontSize: Fs.body, color: on ? p.onAccent : p.ink),
      ),
      showCheckmark: false,
      selected: on,
      onSelected: (_) => onTap(),
    );
  }
}
