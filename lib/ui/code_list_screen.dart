import 'synthesis.dart';

import 'package:flutter/material.dart';

import '../audio/sound.dart';

import 'guide.dart';

import '../battle/blocks.dart';
import '../game/game_state.dart';
import 'block_query.dart';
import 'chip_card.dart';
import 'chip_archive.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// 04 チップ一覧: every owned chip, drawn as a cartridge, with count, rarity and detail. Each
/// block and fusion level is its own card (重撃 and 重撃 +3 are listed
/// apart). Fusion (強化合成) happens here: a spare duplicate gives a card +1.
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
  OverlayEntry? _notice;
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
      // The overlay cannot change while the tree is building.
      WidgetsBinding.instance.addPostFrameCallback((_) => _clear());
    }
  }

  Future<void> _analyze(GameState game, CardKind card) async {
    if (game.analyzable(card.type, card.level) == 0) {
      _notify(
        card.type.secret
            ? tr('合成限定チップは解析できません。', 'Synthesis-only chips cannot be analyzed.')
            : tr(
                'プログラムで使用中のチップは解析できません。プログラムから外すと解析できます。',
                'Chips used in a program cannot be analyzed. Take it out of the program first.',
              ),
      );
      return;
    }
    PracticeScope.done(context, 'analyze-chip');
    final done = await analyzeDialog(context, game, card.type, card.level);
    if (done && mounted) _closeDetail();
  }

  @override
  void dispose() {
    _clear();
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
    return Column(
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
              'synthesize',
              tr('合成', 'Synthesize'),
              tr(
                '使っていないチップを解析し、同じレア度の欠片5個で上位チップに合成します。',
                'Analyze chips you are not using. 5 fragments of the same rarity synthesize a higher chip.',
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
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ChipArchive()));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: BlockQueryBar(
                    query: query,
                    onChanged: (q) {
                      setState(() => _query = q);
                      game.setListSort(q.sort);
                    },
                  ),
                ),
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
                    MaterialPageRoute(builder: (_) => const SynthesisScreen()),
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: cards.isEmpty
              ? Center(
                  child: Text(
                    game.cardKinds.isEmpty
                        ? 'チップがありません'
                        : tr('条件に合うチップがありません', 'No chips match'),
                    style: TextStyle(color: p.muted),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final category in BlockCategory.values)
                      if (cards.any((c) => c.type.category == category)) ...[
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
                          crossAxisCount: 4,
                          mainAxisSpacing: 5,
                          crossAxisSpacing: 5,
                          childAspectRatio: 0.68,
                          children: [
                            for (final c in cards.where(
                              (c) => c.type.category == category,
                            ))
                              ChipCard(
                                raised: true,
                                key: Key('chip-${c.type.name}-${c.level}'),
                                type: c.type,
                                count: game.ownedCountAt(c.type, c.level),
                                level: c.level,
                                selected: c == selected,
                                onTap: () {
                                  setState(() => _selected = c);
                                  PracticeScope.done(
                                    context,
                                    'chip-${c.type.name}-${c.level}',
                                  );
                                },
                              ),
                          ],
                        ),
                      ],
                  ],
                ),
        ),
        if (selected != null &&
            game.ownedCountAt(selected.type, selected.level) > 0)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .43,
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
                  onAnalyze: () => _analyze(game, selected),
                  // The fused copy is now a +1 card, so follow it there.
                  onFuse: () {
                    final err = game.fuseCard(selected.type, selected.level);
                    Sound.fx(err == null ? Sfx.fuse : Sfx.error);
                    if (err != null) {
                      final inUse = game
                          .copiesAt(selected.type, selected.level)
                          .any((b) => game.fileUsing(b.id) != null);
                      _notify(
                        inUse && selected.level < maxBlockLevel
                            ? tr(
                                '使用中のチップは素材にできません。同じ強化値以下の未使用チップがもう1枚必要です。',
                                'Chips in use cannot be material. You need another unused copy at the same level or lower.',
                              )
                            : err,
                      );
                    } else {
                      PracticeScope.done(context, 'fuse-chip');
                      setState(
                        () => _selected = (
                          type: selected.type,
                          level: selected.level + 1,
                        ),
                      );
                    }
                  },
                ),
              ),
            ),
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
    required this.onClose,
  });
  final BlockType type;
  final int level;
  final GameState game;
  final VoidCallback onFuse, onAnalyze, onClose;

  @override
  Widget build(BuildContext context) {
    final target = game.cardFusionTarget(type, level);
    final material = target == null ? null : game.fusionMaterial(type, target);
    final maxed = level >= maxBlockLevel;
    return BlockDetailBody(
      onClose: onClose,
      type: type,
      level: level,
      owned: game.ownedCountAt(type, level),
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
                  maxed
                      ? tr(
                          '強化合成（最大 +$maxBlockLevel）',
                          'Level up (max +$maxBlockLevel)',
                        )
                      : material == null
                      ? tr('強化合成　+${level + 1}へ', 'Level up to +${level + 1}')
                      : tr(
                          '強化合成　+${level + 1}へ（+${material.level}を1枚消費）',
                          'Level up to +${level + 1} (uses one +${material.level})',
                        ),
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
