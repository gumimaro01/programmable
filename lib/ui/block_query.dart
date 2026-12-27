import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

export '../game/catalog.dart' show BlockSort;

/// [s] in the form searches compare: upper and lower case, full-width and
/// ASCII letters, and hiragana and katakana all count as the same.
String _searchForm(String s) => String.fromCharCodes([
  for (final c in s.toLowerCase().runes)
    if (c == 0x3000)
      0x20 // full-width space
    else if (c >= 0xff01 && c <= 0xff5e)
      c - 0xfee0
    else if (c >= 0x3041 && c <= 0x3096)
      c + 0x60
    else
      c,
]).toLowerCase();

/// Search, filter and sort of the owned blocks. Empty sets mean "every
/// category" and "every rarity".
@immutable
class BlockQuery {
  const BlockQuery({
    this.categories = const {},
    this.rarities = const {},
    this.freeOnly = false,
    this.sort = BlockSort.standard,
    this.searching = false,
    this.text = '',
    this.inEffect = false,
  });

  final Set<BlockCategory> categories;
  final Set<Rarity> rarities;

  /// Only cards with a copy not used by any file.
  final bool freeOnly;
  final BlockSort sort;

  /// Whether the search box is open.
  final bool searching;

  /// What is typed into the search box. Several words must all be found.
  final String text;

  /// Search the effect texts instead of the names.
  final bool inEffect;

  /// How many filter conditions are on (shown on the フィルタ button).
  int get activeFilters =>
      categories.length + rarities.length + (freeOnly ? 1 : 0);

  BlockQuery copyWith({
    Set<BlockCategory>? categories,
    Set<Rarity>? rarities,
    bool? freeOnly,
    BlockSort? sort,
    bool? searching,
    String? text,
    bool? inEffect,
  }) => BlockQuery(
    categories: categories ?? this.categories,
    rarities: rarities ?? this.rarities,
    freeOnly: freeOnly ?? this.freeOnly,
    sort: sort ?? this.sort,
    searching: searching ?? this.searching,
    text: text ?? this.text,
    inEffect: inEffect ?? this.inEffect,
  );

  /// The query with every filter off and the same search and sort.
  BlockQuery cleared() =>
      copyWith(categories: const {}, rarities: const {}, freeOnly: false);

  /// The query with the search box closed. That also ends the search, so
  /// that no chip is hidden by a text that is not on screen.
  BlockQuery searchClosed() => copyWith(searching: false, text: '');

  /// Whether the chip has every word of [text] in its name, or in what the
  /// chip cards say about its effect. The finer points behind 詳細説明 are
  /// left out: the combo rule there is the same for all multi-hit chips.
  bool _found(CardKind c) {
    final words = _searchForm(text).split(' ').where((w) => w.isNotEmpty);
    if (words.isEmpty) return true;
    final (:type, :level) = c;
    final target = _searchForm(
      inEffect
          ? '${blockDescription(type, level)}\n${blockSummary(type, level)}'
          : blockName(type, level),
    );
    return words.every(target.contains);
  }

  /// With [file] (the program being edited), a card is free when a copy
  /// can still go into that file; otherwise when a copy is in no file.
  bool matches(GameState game, CardKind c, {SavedFile? file}) =>
      (categories.isEmpty || categories.contains(c.type.category)) &&
      (rarities.isEmpty || rarities.contains(rarityOf(c.type))) &&
      (!freeOnly ||
          (file == null
                  ? game.freeCountAt(c.type, c.level)
                  : game.placeableCount(file, c.type, level: c.level)) >
              0) &&
      _found(c);

  /// [game]'s cards (each block and fusion level once), filtered and sorted.
  /// The levels of one block always stay together, highest first, at the
  /// place of the one that [sort] puts first.
  List<CardKind> apply(GameState game, {SavedFile? file}) {
    final base = game.cardKinds; // oldest owned first
    final order = <BlockType, int>{};
    for (final c in base) {
      order.putIfAbsent(c.type, () => order.length);
    }
    int standard(CardKind a, CardKind b) =>
        order[a.type]!.compareTo(order[b.type]!);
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
    final groups = <BlockType, List<CardKind>>{};
    for (final c in base) {
      if (matches(game, c, file: file)) (groups[c.type] ??= []).add(c);
    }
    final first = {
      for (final MapEntry(key: t, value: cards) in groups.entries)
        t: cards.reduce((a, b) => cmp(b, a) < 0 ? b : a),
    };
    final types = groups.keys.toList()
      ..sort((a, b) {
        final r = cmp(first[a]!, first[b]!);
        return r != 0 ? r : standard(first[a]!, first[b]!);
      });
    return [
      for (final t in types)
        ...groups[t]!..sort((a, b) => b.level.compareTo(a.level)),
    ];
  }
}

/// The 「フィルタ」, 「並び替え」 and 「検索」 buttons. The first two open a
/// bottom sheet, the last one a [BlockSearchBox], which the screen shows
/// while [BlockQuery.searching]. Changes apply right away.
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
    final active = style.copyWith(
      side: WidgetStatePropertyAll(
        BorderSide(color: p.accent, width: p.border),
      ),
    );
    final gap = SizedBox(width: compact ? 6 : 8);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          key: const Key('block-filter'),
          style: n > 0 ? active : style,
          icon: const Icon(Icons.filter_list, size: 18),
          label: Text(
            n > 0 ? tr('フィルタ($n)', 'Filter ($n)') : tr('フィルタ', 'Filter'),
          ),
          onPressed: () => _openFilter(context),
        ),
        gap,
        OutlinedButton.icon(
          key: const Key('block-sort'),
          style: style,
          icon: const Icon(Icons.sort, size: 18),
          label: Text(tr('並び替え', 'Sort')),
          onPressed: () => _openSort(context),
        ),
        gap,
        OutlinedButton.icon(
          key: const Key('block-search'),
          style: query.searching ? active : style,
          icon: const Icon(Icons.search, size: 18),
          label: Text(tr('検索', 'Search')),
          onPressed: () => onChanged(
            query.searching
                ? query.searchClosed()
                : query.copyWith(searching: true),
          ),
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
    final owned = {
      for (final b in GameScope.of(context).inventory) b.type.rarity,
    };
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
                      for (final r in Rarity.values)
                        // A secret rarity shows up with its first chip.
                        if (Rarity.publicTiers.contains(r) || owned.contains(r))
                          _Toggle(
                            key: Key('filter-rarity-${r.name}'),
                            label: r.label,
                            on: q.rarities.contains(r),
                            onTap: () => set(
                              q.copyWith(rarities: toggle(q.rarities, r)),
                            ),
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

/// The search box under the [BlockQueryBar], with the button that switches
/// between searching names and effects at its right.
class BlockSearchBox extends StatefulWidget {
  const BlockSearchBox({
    super.key,
    required this.query,
    required this.onChanged,
  });

  static const double height = 44;

  final BlockQuery query;
  final ValueChanged<BlockQuery> onChanged;

  @override
  State<BlockSearchBox> createState() => _BlockSearchBoxState();
}

class _BlockSearchBoxState extends State<BlockSearchBox> {
  late final _text = TextEditingController(text: widget.query.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.query;
    return SizedBox(
      height: BlockSearchBox.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: TextField(
              key: const Key('search-field'),
              controller: _text,
              autofocus: true,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              textAlignVertical: TextAlignVertical.center,
              // At least 16: Safari on iOS zooms the web version in on a field
              // with smaller text, and leaves it zoomed.
              style: const TextStyle(fontSize: Fs.title),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                hintText: q.inEffect
                    ? tr('効果の文で検索', 'Search effects')
                    : tr('チップ名で検索', 'Search names'),
                suffixIcon: q.text.isEmpty
                    ? null
                    : IconButton(
                        key: const Key('search-clear'),
                        tooltip: tr('クリア', 'Clear'),
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _text.clear();
                          widget.onChanged(q.copyWith(text: ''));
                        },
                      ),
              ),
              onChanged: (v) => widget.onChanged(q.copyWith(text: v)),
              // The keyboard makes room for the chips as soon as they, or
              // anything else, are touched.
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
            ),
          ),
          const SizedBox(width: 8),
          // Counts as part of the field: the keyboard stays.
          TextFieldTapRegion(
            child: OutlinedButton.icon(
              key: const Key('search-mode'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                textStyle: const TextStyle(
                  fontFamily: appFont,
                  fontSize: Fs.body,
                ),
              ),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text(q.inEffect ? tr('効果', 'Effect') : tr('名前', 'Name')),
              onPressed: () =>
                  widget.onChanged(q.copyWith(inEffect: !q.inEffect)),
            ),
          ),
        ],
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
