import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/dps.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/code_view.dart';
import '../game/game_state.dart';
import 'widgets.dart';

/// Owned-block filter used by the edit and code list screens.
enum BlockFilter {
  all('全て'),
  attack('攻撃'),
  special('必殺'),
  mod('MOD');

  const BlockFilter(this.label);
  final String label;

  bool matches(BlockType t) => switch (this) {
    BlockFilter.all => true,
    BlockFilter.attack => t.category == BlockCategory.attack,
    BlockFilter.special => t.category == BlockCategory.special,
    BlockFilter.mod => t.category == BlockCategory.mod,
  };

  static Map<BlockFilter, String> get options => {
    for (final f in values) f: f.label,
  };
}

/// 03 プログラム編集. Two views: 簡易表示 (blocks) and 通常表示 (code).
/// Edits apply right away; there is no separate save step.
class ProgramEditScreen extends StatefulWidget {
  const ProgramEditScreen({super.key, required this.file});
  final SavedFile file;

  @override
  State<ProgramEditScreen> createState() => _ProgramEditScreenState();
}

class _ProgramEditScreenState extends State<ProgramEditScreen> {
  bool _codeView = false;
  BlockFilter _filter = BlockFilter.all;

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _rename(GameState game) async {
    final controller = TextEditingController(text: widget.file.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ファイル名'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (name != null) game.renameFile(widget.file, name);
  }

  String? _place(GameState game, CardKind c, {int? at}) {
    final err = game.addBlock(widget.file, c.type, level: c.level, at: at);
    if (err != null) _toast(err);
    return err;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final file = widget.file;
    final hw = game.hardware;
    final cost = game.costOf(file);
    final dps = estimateDps(game.toProgram(file), cpuSpeed: hw.cpuSpeed);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: '戻る',
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: file.name,
            ),
            Expanded(
              child: ListView(
                key: const Key('program-edit-list'),
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Meter(
                          label: 'SSD（ブロック容量）',
                          valueText:
                              '${file.blockIds.length} / ${hw.ssdBlocks}',
                          value: file.blockIds.length / hw.ssdBlocks,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Meter(
                          label: 'RAM（GB）',
                          valueText: '${gb(cost)} / ${gb(game.maxRamGb)}',
                          value: cost / game.maxRamGb,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text(
                        '想定DPS',
                        style: TextStyle(
                          fontSize: Fs.caption,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        dps.toStringAsFixed(1),
                        key: const Key('estimated-dps'),
                        style: TextStyle(
                          fontSize: Fs.title,
                          fontWeight: FontWeight.bold,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '通常の敵・30秒平均（このファイル単体）',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: Fs.caption,
                            color: p.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '実行順（上から順に実行）',
                          style: TextStyle(fontSize: Fs.body, color: p.muted),
                        ),
                      ),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        segments: const [
                          ButtonSegment(value: false, label: Text('簡易')),
                          ButtonSegment(value: true, label: Text('コード')),
                        ],
                        selected: {_codeView},
                        onSelectionChanged: (s) =>
                            setState(() => _codeView = s.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_codeView)
                    DragTarget<CardKind>(
                      onAcceptWithDetails: (d) => _place(game, d.data),
                      builder: (context, candidates, _) => Container(
                        decoration: candidates.isEmpty
                            ? null
                            : BoxDecoration(
                                border: Border.all(color: p.accent, width: 2),
                                borderRadius: p.br,
                              ),
                        child: _CodeView(file: file, game: game),
                      ),
                    )
                  else
                    ..._blockRows(game, file),
                  const SizedBox(height: 4),
                  Text(
                    '↻ 最後まで実行したら先頭に戻る',
                    style: TextStyle(fontSize: Fs.caption, color: p.muted),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => _rename(game),
                        child: const Text('名前を変更'),
                      ),
                      const Spacer(),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: p.danger),
                        onPressed: () {
                          game.deleteFile(file);
                          Navigator.of(context).pop();
                        },
                        child: const Text('ファイルを削除'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _OwnedPanel(
              game: game,
              filter: _filter,
              onFilter: (f) => setState(() => _filter = f),
              onTap: (c) => _place(game, c),
            ),
          ],
        ),
      ),
    );
  }

  /// One row per SSD slot: the placed blocks, then empty slots. Blocks from
  /// the owned list can be dropped on any row; on a placed block the new one
  /// goes in its place and the rest move down, on an empty slot it goes at
  /// the end.
  List<Widget> _blockRows(GameState game, SavedFile file) {
    final p = context.pal;
    final slots = math.max(game.hardware.ssdBlocks, file.blockIds.length);
    return [
      for (var i = 0; i < slots; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: DragTarget<CardKind>(
            key: Key('slot-$i'),
            onAcceptWithDetails: (d) =>
                _place(game, d.data, at: i < file.blockIds.length ? i : null),
            builder: (context, candidates, _) {
              final hover = candidates.isNotEmpty;
              if (i < file.blockIds.length) {
                final b = game.block(file.blockIds[i]);
                return _BlockRow(
                  index: i,
                  type: b.type,
                  level: b.level,
                  highlight: hover,
                  onUp: i > 0 ? () => game.moveBlock(file, i, i - 1) : null,
                  onDown: i < file.blockIds.length - 1
                      ? () => game.moveBlock(file, i, i + 1)
                      : null,
                  onRemove: () => game.removeBlockAt(file, i),
                );
              }
              return _EmptySlot(index: i, highlight: hover);
            },
          ),
        ),
      Text(
        '下の所持ブロックを行へドラッグ、またはタップで追加。長押しで効果を表示',
        style: TextStyle(fontSize: Fs.caption, color: p.muted),
      ),
    ];
  }
}

/// An empty SSD slot in the 簡易 view, waiting for a dropped block.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.index, required this.highlight});
  final int index;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            (index + 1).toString().padLeft(2, '0'),
            style: TextStyle(fontSize: Fs.caption, color: p.muted),
          ),
        ),
        Expanded(
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlight ? p.accent.withValues(alpha: 0.15) : null,
              border: Border.all(
                color: highlight ? p.accent : p.line,
                width: highlight ? 2 : 1,
              ),
              borderRadius: p.br,
            ),
            child: Text(
              highlight ? 'ここに配置' : '空き',
              style: TextStyle(
                fontSize: Fs.caption,
                color: highlight ? p.accent : p.muted,
              ),
            ),
          ),
        ),
        // Same width as the up / down / remove buttons of a placed row.
        const SizedBox(width: 120),
      ],
    );
  }
}

/// The owned blocks, fixed at the bottom of the screen. Drag one up onto a
/// row to place it, tap to add it at the end, press and hold for its effect.
class _OwnedPanel extends StatelessWidget {
  const _OwnedPanel({
    required this.game,
    required this.filter,
    required this.onFilter,
    required this.onTap,
  });

  final GameState game;
  final BlockFilter filter;
  final ValueChanged<BlockFilter> onFilter;
  final ValueChanged<CardKind> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final kinds = [
      for (final c in game.cardKinds)
        if (filter.matches(c.type)) c,
    ];
    return Container(
      key: const Key('owned-panel'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: p.navBar,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text(
                '所持コードブロック',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              FilterChips<BlockFilter>(
                options: BlockFilter.options,
                selected: filter,
                onSelected: onFilter,
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 96,
            child: kinds.isEmpty
                ? Center(
                    child: Text(
                      'ブロックがありません',
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                  )
                : GridView.count(
                    key: const Key('owned-blocks'),
                    scrollDirection: Axis.horizontal,
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 44 / 170,
                    children: [
                      // Each fusion level is its own card.
                      for (final c in kinds) _draggable(context, c),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _draggable(BuildContext context, CardKind c) {
    final free = game.freeCountAt(c.type, c.level);
    Widget chip() => _OwnedChip(
      type: c.type,
      level: c.level,
      free: free,
      owned: game.ownedCountAt(c.type, c.level),
      onTap: () => onTap(c),
    );
    return Draggable<CardKind>(
      key: Key('owned-${c.type.name}-${c.level}'),
      data: c,
      // Up / down starts a drag; sideways scrolls the list.
      affinity: Axis.vertical,
      maxSimultaneousDrags: free > 0 ? 1 : 0,
      feedback: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: 170,
          height: 44,
          child: Theme(data: Theme.of(context), child: chip()),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: chip()),
      child: HoldForDetail(type: c.type, level: c.level, child: chip()),
    );
  }
}

class _BlockRow extends StatelessWidget {
  const _BlockRow({
    required this.index,
    required this.type,
    this.level = 0,
    this.highlight = false,
    required this.onUp,
    required this.onDown,
    required this.onRemove,
  });

  final int index;
  final BlockType type;
  final int level;

  /// A dragged block is over this row.
  final bool highlight;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rare = p.rarity(rarityOf(type));
    return Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            (index + 1).toString().padLeft(2, '0'),
            style: TextStyle(fontSize: Fs.caption, color: p.muted),
          ),
        ),
        Expanded(
          child: HoldForDetail(
            type: type,
            level: level,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: highlight ? p.accent.withValues(alpha: 0.15) : p.surface,
                border: Border.all(
                  color: highlight ? p.accent : rare,
                  width: p.border + (highlight ? 1.5 : 0.5),
                ),
                boxShadow: p.glowOf(rare, blur: 6),
                borderRadius: p.br,
              ),
              child: Row(
                children: [
                  BlockTag(type),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      blockName(type, level),
                      style: TextStyle(
                        color: p.ink,
                        fontWeight: FontWeight.bold,
                        fontSize: Fs.body,
                      ),
                    ),
                  ),
                  Text(
                    '${gb(type.costGb)}GB',
                    style: TextStyle(color: p.muted, fontSize: Fs.caption),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: '上へ',
          icon: const Icon(Icons.arrow_upward, size: 18),
          onPressed: onUp,
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: '下へ',
          icon: const Icon(Icons.arrow_downward, size: 18),
          onPressed: onDown,
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: '外す',
          icon: const Icon(Icons.close, size: 18),
          onPressed: onRemove,
        ),
      ],
    );
  }
}

class _OwnedChip extends StatelessWidget {
  const _OwnedChip({
    required this.type,
    this.level = 0,
    required this.free,
    required this.owned,
    required this.onTap,
  });

  final BlockType type;
  final int level;
  final int free;
  final int owned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final usable = free > 0;
    return InkWell(
      onTap: onTap,
      borderRadius: p.br,
      child: Container(
        width: 170,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: usable ? p.surface : p.track,
          border: Border.all(
            color: usable ? p.rarity(rarityOf(type)) : p.line,
            width: p.border,
          ),
          borderRadius: p.br,
        ),
        child: Row(
          children: [
            BlockTag(type),
            const SizedBox(width: 6),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      blockName(type, level),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: Fs.body,
                        fontWeight: FontWeight.bold,
                        color: usable ? p.ink : p.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${gb(type.costGb)}GB',
                    style: TextStyle(
                      fontSize: Fs.caption,
                      color: usable ? p.ink : p.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Text(
              usable ? '$free/$owned' : '使用中',
              style: TextStyle(fontSize: Fs.caption, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _CodeView extends StatelessWidget {
  const _CodeView({required this.file, required this.game});
  final SavedFile file;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final style = TextStyle(
      color: p.consoleFg,
      fontSize: Fs.body,
      fontFamily: appFont,
      height: 1.5,
    );
    final ids = file.blockIds;
    final header = programHeader(file.name);
    var lineNo = 0;
    Widget plain(String text) =>
        Text('${(++lineNo).toString().padLeft(2)}  $text', style: style);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.consoleBg,
        borderRadius: p.br,
        border: p.dark ? Border.all(color: p.line) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in header) plain(l),
          if (ids.isEmpty) plain(emptyProgramLine),
          for (var i = 0; i < ids.length; i++)
            _CodeLine(
              key: ValueKey('code-line-$i'),
              text:
                  '${(++lineNo).toString().padLeft(2)}  '
                  '${programStatement(game.block(ids[i]).type)}',
              style: style,
              onUp: i > 0 ? () => game.moveBlock(file, i, i - 1) : null,
              onDown: i < ids.length - 1
                  ? () => game.moveBlock(file, i, i + 1)
                  : null,
              onRemove: () => game.removeBlockAt(file, i),
            ),
          for (final l in programFooter) plain(l),
        ],
      ),
    );
  }
}

/// One statement line in the code view, with move up / move down / delete.
class _CodeLine extends StatelessWidget {
  const _CodeLine({
    super.key,
    required this.text,
    required this.style,
    required this.onUp,
    required this.onDown,
    required this.onRemove,
  });

  final String text;
  final TextStyle style;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onRemove;

  Widget _button(
    Color color,
    IconData icon,
    String tooltip,
    VoidCallback? onPressed,
  ) => IconButton(
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    tooltip: tooltip,
    color: color,
    disabledColor: color.withValues(alpha: 0.25),
    icon: Icon(icon, size: 16),
    onPressed: onPressed,
  );

  @override
  Widget build(BuildContext context) {
    final fg = context.pal.consoleFg;
    return Row(
      children: [
        Expanded(
          child: Text(text, style: style, overflow: TextOverflow.ellipsis),
        ),
        _button(fg, Icons.arrow_upward, '行を上へ', onUp),
        _button(fg, Icons.arrow_downward, '行を下へ', onDown),
        _button(fg, Icons.delete_outline, '行を削除', onRemove),
      ],
    );
  }
}
