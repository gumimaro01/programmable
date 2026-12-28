import 'dart:math' as math;

import 'synthesis.dart';

import 'package:flutter/material.dart';

import '../audio/sound.dart';

import 'guide.dart';

import '../battle/blocks.dart';
import '../game/game_state.dart';
import 'block_query.dart';
import 'bulk_analyze.dart';
import 'chip_card.dart';
import 'chip_archive.dart';
import 'fusion.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// 04 チップ一覧: every owned chip, drawn as a cartridge, with count, rarity and detail. Each
/// block and fusion level is its own card (重撃 and 重撃 +3 are listed
/// apart). Fusion (強化合成) happens here: spare duplicates raise a card.
class CodeListScreen extends StatefulWidget {
  const CodeListScreen({super.key, this.active = true});

  /// Whether this tab is the one on screen. Leaving it closes the detail.
  final bool active;

  @override
  State<CodeListScreen> createState() => _CodeListScreenState();
}

class _CodeListScreenState extends State<CodeListScreen> {
  BlockQuery _query = const BlockQuery();
  CardKind? _selected;

  /// 一括解析: the copies picked so far, while the list is open for picking.
  /// Tapping a chip then picks it instead of opening its detail.
  BulkPicks? _picks;

  /// 一括お気に入り: tapping a chip puts its star on or takes it off.
  bool _starring = false;
  OverlayEntry? _notice;
  final _scroll = ScrollController();

  /// The card the last fusion made, and the key that finds it in the list.
  CardKind? _fused;
  final _fusedKey = GlobalKey();

  void _clear() {
    _notice?.remove();
    _notice?.dispose();
    _notice = null;
  }

  void _closeDetail() {
    _clear();
    if (_selected != null) setState(() => _selected = null);
  }

  @override
  void didUpdateWidget(CodeListScreen old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active) {
      _selected = null;
      _picks = null;
      _starring = false;
      // The overlay cannot change while the tree is building.
      WidgetsBinding.instance.addPostFrameCallback((_) => _clear());
    }
  }

  void _setQuery(BlockQuery q) {
    final old = _query;
    // The keyboard comes up: a detail would leave no room for the list.
    if (q.searching && !old.searching) _closeDetail();
    // Every search starts at the first chip.
    if ((q.text != old.text || q.inEffect != old.inEffect) &&
        _scroll.hasClients) {
      _scroll.jumpTo(0);
    }
    setState(() => _query = q);
    GameScope.of(context).setListSort(q.sort);
  }

  /// Whether [card] can be analyzed; says why not if it cannot.
  bool _canAnalyze(GameState game, CardKind card) {
    if (game.analyzable(card.type, card.level) > 0) return true;
    _notify(
      !game.fragmentTiers.contains(card.type.rarity)
          ? tr('合成限定チップは解析できません。', 'Synthesis-only chips cannot be analyzed.')
          : game.isFavorite(card)
          ? tr(
              'お気に入りのチップは解析できません。星を外すと解析できます。',
              'Favorites cannot be analyzed. Remove the star first.',
            )
          : tr(
              'プログラムで使用中のチップは解析できません。プログラムから外すと解析できます。',
              'Chips used in a program cannot be analyzed. Take it out of the program first.',
            ),
    );
    return false;
  }

  void _toggleFavorite(GameState game, CardKind card) {
    Sound.fx(Sfx.toggle);
    game.toggleFavorite(card);
  }

  /// 一括解析: a tap picks a chip or lets it go again.
  void _togglePick(GameState game, CardKind card) {
    final picks = _picks!;
    if (picks[card] == 0 && !_canAnalyze(game, card)) {
      Sound.fx(Sfx.error);
      return;
    }
    Sound.fx(Sfx.toggle);
    setState(() {
      if (picks[card] > 0) {
        picks.set(card, 0);
      } else {
        picks.pick(game, card);
      }
    });
  }

  Future<void> _analyzePicks(GameState game) async {
    final picks = _picks!;
    if (!await confirmBulkAnalyze(context, game, picks) || !mounted) return;
    final done = game.analyzeMany(picks.counts);
    Sound.fx(done ? Sfx.fuse : Sfx.error);
    if (!done) return;
    setState(() => _picks = null);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            tr(
              '${picks.total}枚を解析しました　${gainText(picks.gain)}',
              'Analyzed ${picks.total} chips  ${gainText(picks.gain)}',
            ),
          ),
        ),
      );
  }

  Future<void> _analyze(GameState game, CardKind card) async {
    if (!_canAnalyze(game, card)) return;
    PracticeScope.done(context, 'analyze-chip');
    final done = await analyzeDialog(context, game, card.type, card.level);
    if (done && mounted) _closeDetail();
  }

  /// 強化合成: preview, fusion, result. The detail closes behind the result
  /// and the list scrolls to the fused chip.
  Future<void> _fuse(GameState game, CardKind card) async {
    final (:type, :level) = card;
    final error = game.fuseCardError(type, level);
    if (error != null) {
      Sound.fx(Sfx.error);
      final inUse = game
          .copiesAt(type, level)
          .any((b) => game.fileUsing(b.id) != null);
      _notify(
        game.favoritesBlockFusion(type, level)
            ? GameState.favoriteMaterialText
            : inUse && level < game.levelCapOf(type)
            ? tr(
                '使用中のチップは素材にできません。未使用の同じチップがもう1枚必要です。',
                'Chips in use cannot be material. You need another unused copy.',
              )
            : error,
      );
      return;
    }
    _clear();
    PracticeScope.done(context, 'fuse-chip');
    final picks = await confirmFusion(context, game, type, level);
    if (picks == null || !mounted) return;
    final to = game.fusedLevel(type, level, picks);
    if (game.fuseCard(type, level, picks) != null) return;
    Sound.fx(Sfx.fuse);
    PracticeScope.done(context, 'fuse-ok');
    final fused = (type: type, level: to);
    setState(() {
      _selected = null;
      _fused = fused;
      // The raised copy may be one in a file, which 空きがあるものだけ would hide.
      if (!_query.matches(game, fused)) {
        _query = _query.copyWith(freeOnly: false);
      }
      // Its new level may not fit the searched text (威力18).
      if (!_query.matches(game, fused)) _query = _query.searchClosed();
    });
    _scrollToFused();
    await showFusionResult(context, game, type, level, picks);
    if (mounted) PracticeScope.done(context, 'fusion-closed');
  }

  /// Brings the fused chip into view. The list builds its categories only
  /// near the screen, so if the chip's one is not there, this pages through
  /// the list from the top until it is.
  void _scrollToFused({bool paging = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final card = _fusedKey.currentContext;
      if (card != null) {
        Scrollable.ensureVisible(card, alignment: .5);
        return;
      }
      final at = _scroll.position;
      if (paging && at.pixels >= at.maxScrollExtent) return;
      _scroll.jumpTo(
        paging
            ? (at.pixels + at.viewportDimension).clamp(0, at.maxScrollExtent)
            : 0,
      );
      _scrollToFused(paging: true);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _clear();
    _scroll.dispose();
    super.dispose();
  }

  void _notify(String message) {
    _clear();
    _notice = OverlayEntry(
      builder: (context) => IgnorePointer(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: 0),
            duration: const Duration(milliseconds: 1900),
            curve: const Interval(.68, 1, curve: Curves.easeOut),
            onEnd: _clear,
            builder: (context, v, child) => Opacity(opacity: v, child: child),
            child: Material(
              key: const Key('fusion-notice'),
              elevation: 10,
              color: const Color(0xff182434),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 270),
                padding: const EdgeInsets.all(18),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_notice!);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final query = _query.copyWith(sort: game.listSort);
    final cards = query.apply(game);
    final selected = _selected;
    final picks = _picks;
    final list = LayoutBuilder(
      builder: (context, area) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeader(
            title: tr('チップ一覧', 'Chips'),
            help: [
              Tip(
                'block-filter',
                tr('絞り込み', 'Filter'),
                tr(
                  '種類、レア度、未使用の条件で探せます。チップをタップして詳細・強化・解析を確認できます。',
                  'Search by type, rarity or unused. Tap a chip for details, level-ups and analysis.',
                ),
              ),
              Tip(
                'block-sort',
                tr('並び替え', 'Sort'),
                tr(
                  '標準はカテゴリごとに入手した順です。レア度やコスト順にも変更できます。',
                  'By default, chips are grouped by category in the order you got them. You can also sort by rarity or cost.',
                ),
              ),
              Tip(
                'block-search',
                tr('検索', 'Search'),
                tr(
                  '入力した文字でチップを探せます。右のボタンで、名前と効果のどちらから探すかを切り替えます。',
                  'Finds chips by the text you type. The button on the right switches between names and effects.',
                ),
              ),
              Tip(
                'synthesize',
                tr('合成', 'Synthesize'),
                tr(
                  '使っていないチップを解析し、同じレア度の欠片5個で上位チップに合成します。',
                  'Analyze chips you are not using. 5 fragments of the same rarity synthesize a higher chip.',
                ),
              ),
              Tip(
                'bulk-analyze',
                tr('一括解析', 'Bulk analysis'),
                tr(
                  'チップをタップして選び、−と+で枚数を決めて、何種類でもまとめて解析できます。',
                  'Tap chips to pick them, set how many with − and +, and analyze them all at once.',
                ),
              ),
              Tip(
                'bulk-favorite',
                tr('一括お気に入り', 'Bulk favorites'),
                tr(
                  'チップをタップするだけで、お気に入りの登録と解除ができます。お気に入りのチップは、強化の素材や解析に使われません。',
                  'Just tap chips to add or remove their star. Favorites are never used as level-up material or analyzed.',
                ),
              ),
              Tip(
                'archive',
                tr('図鑑', 'Archive'),
                tr(
                  '登録済みチップを確認して、同レアの欠片で複製できます。',
                  'Check registered chips and copy them with fragments of the same rarity.',
                ),
              ),
            ],
            trailing: tr(
              '所持 ${game.inventory.length}個',
              'Owned ${game.inventory.length}',
            ),
            action: TextButton.icon(
              key: const Key('archive'),
              icon: const Icon(Icons.menu_book, size: 18),
              label: Text(tr('図鑑', 'Archive')),
              onPressed: () {
                _closeDetail();
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ChipArchive()));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            // One line on tablets, two on phones.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 6,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: BlockQueryBar(query: query, onChanged: _setQuery),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (picks != null)
                        OutlinedButton(
                          key: const Key('bulk-cancel'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => setState(() => _picks = null),
                          child: Text(tr('やめる', 'Cancel')),
                        )
                      else if (_starring)
                        FilledButton(
                          key: const Key('bulk-favorite-done'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: () => setState(() => _starring = false),
                          child: Text(tr('完了', 'Done')),
                        )
                      else ...[
                        OutlinedButton.icon(
                          key: const Key('bulk-favorite'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(Icons.star, size: 16),
                          label: Text(tr('一括お気に入り', 'Favorites')),
                          onPressed: () {
                            _closeDetail();
                            setState(() => _starring = true);
                          },
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton(
                          key: const Key('bulk-analyze'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () {
                            _closeDetail();
                            setState(() => _picks = BulkPicks());
                          },
                          child: Text(tr('一括解析', 'Analyze')),
                        ),
                        const SizedBox(width: 6),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(Icons.auto_awesome, size: 16),
                          key: const Key('synthesize'),
                          label: Text(tr('合成', 'Synthesize')),
                          onPressed: () {
                            _closeDetail();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SynthesisScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_starring)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                tr(
                  'タップでお気に入りの登録・解除ができます',
                  'Tap chips to add or remove their star',
                ),
                key: const Key('bulk-favorite-hint'),
                style: TextStyle(color: p.accent, fontSize: Fs.body),
              ),
            ),
          if (query.searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: BlockSearchBox(query: query, onChanged: _setQuery),
            ),
          if (picks != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                children: [
                  TextButton(
                    key: const Key('bulk-spares'),
                    onPressed: () {
                      Sound.fx(Sfx.toggle);
                      setState(() => picks.pickSpares(game, cards));
                    },
                    child: Text(tr('1枚残して余りを選択', 'Pick spares, keep one each')),
                  ),
                  TextButton(
                    key: const Key('bulk-clear'),
                    onPressed: picks.isEmpty
                        ? null
                        : () => setState(picks.clear),
                    child: Text(tr('選択をクリア', 'Clear')),
                  ),
                ],
              ),
            ),
          Expanded(
            child: cards.isEmpty
                ? Center(
                    child: Text(
                      game.cardKinds.isEmpty
                          ? tr('チップがありません', 'No chips')
                          : tr('条件に合うチップがありません', 'No chips match'),
                      style: TextStyle(color: p.muted),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, box) => ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: [
                        for (final category in BlockCategory.values)
                          if (cards.any(
                            (c) => c.type.category == category,
                          )) ...[
                            CategoryBar(
                              category,
                              count: cards
                                  .where((c) => c.type.category == category)
                                  .length,
                            ),
                            GridView.count(
                              shrinkWrap: true,
                              primary: false,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: EdgeInsets.zero,
                              crossAxisCount: columnsFor(
                                box.maxWidth - 16,
                                itemWidth: chipCardWidth,
                                gap: 5,
                                min: 4,
                              ),
                              mainAxisSpacing: 5,
                              crossAxisSpacing: 5,
                              childAspectRatio: 0.68,
                              children: [
                                for (final c in cards.where(
                                  (c) => c.type.category == category,
                                ))
                                  KeyedSubtree(
                                    key: c == _fused ? _fusedKey : null,
                                    child: _card(game, c),
                                  ),
                              ],
                            ),
                          ],
                      ],
                    ),
                  ),
          ),
          if (picks != null)
            BulkAnalyzeBar(picks: picks, onAnalyze: () => _analyzePicks(game)),
          if (selected != null &&
              game.ownedCountAt(selected.type, selected.level) > 0)
            ConstrainedBox(
              constraints: BoxConstraints(
                // With the search box open, the keyboard can take half of the
                // screen: the bars above the list and a bit of it stay.
                maxHeight: math.min(
                  MediaQuery.sizeOf(context).height * .43,
                  query.searching
                      ? math.max(0, area.maxHeight - 260)
                      : double.infinity,
                ),
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: _Detail(
                    onClose: () {
                      setState(() => _selected = null);
                      PracticeScope.done(context, 'training-detail');
                    },
                    type: selected.type,
                    level: selected.level,
                    game: game,
                    onFavorite: () => _toggleFavorite(game, selected),
                    onAnalyze: () => _analyze(game, selected),
                    onFuse: () => _fuse(game, selected),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    // The system's back button leaves the picking first.
    return PopScope<void>(
      canPop: picks == null && !_starring,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() {
          _picks = null;
          _starring = false;
        });
      },
      child: list,
    );
  }

  /// One card of the list. While picking for 一括解析 a picked one has its
  /// count with − and + on it, and those that cannot be analyzed are dim.
  Widget _card(GameState game, CardKind c) {
    final id = '${c.type.name}-${c.level}';
    final picks = _picks;
    final card = ChipCard(
      raised: true,
      key: Key('chip-$id'),
      type: c.type,
      count: game.ownedCountAt(c.type, c.level),
      level: c.level,
      favorite: game.isFavorite(c),
      selected: picks != null ? picks[c] > 0 : c == _selected,
      onTap: () {
        if (picks != null) {
          _togglePick(game, c);
          return;
        }
        if (_starring) {
          _toggleFavorite(game, c);
          return;
        }
        setState(() => _selected = c);
        PracticeScope.done(context, 'chip-$id');
      },
    );
    if (picks == null) return card;
    final cap = game.analyzable(c.type, c.level);
    if (cap == 0) return Opacity(opacity: .35, child: card);
    return Stack(
      fit: StackFit.expand,
      children: [
        card,
        if (picks[c] > 0)
          PickStepper(
            id: id,
            count: picks[c],
            cap: cap,
            onChanged: (n) => setState(() => picks.set(c, n)),
          ),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.type,
    required this.level,
    required this.game,
    required this.onFuse,
    required this.onAnalyze,
    required this.onFavorite,
    required this.onClose,
  });
  final BlockType type;
  final int level;
  final GameState game;
  final VoidCallback onFuse, onAnalyze, onFavorite, onClose;

  @override
  Widget build(BuildContext context) {
    final materials = game.cardFusionMaterials(type, level);
    final spares = materials.values.fold(0, (a, b) => a + b);
    final cap = game.levelCapOf(type);
    // Without a duplicate, what one would give.
    final to = withCommas(
      game.fusedLevel(type, level, spares == 0 ? const {0: 1} : materials),
    );
    return BlockDetailBody(
      onClose: onClose,
      type: type,
      level: level,
      owned: game.ownedCountAt(type, level),
      favorite: game.isFavorite((type: type, level: level)),
      onFavorite: onFavorite,
      footer: Row(
        children: [
          Expanded(
            child: FilledButton(
              key: const Key('fuse-chip'),
              style: primaryButton(),
              onPressed: onFuse,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  level >= cap
                      ? tr(
                          '強化合成（最大 +${withCommas(cap)}）',
                          'Level up (max +${withCommas(cap)})',
                        )
                      : spares <= 1
                      ? tr('強化合成　+$toへ', 'Level up to +$to')
                      // Which ones to use is picked in the preview.
                      : tr('強化合成　最大+$toへ', 'Level up to +$to at most'),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            key: const Key('analyze-chip'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 9),
            ),
            onPressed: onAnalyze,
            child: Text(tr('解析', 'Analyze')),
          ),
        ],
      ),
    );
  }
}
