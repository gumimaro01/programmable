import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../battle/dps.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'home_shell.dart';
import 'program_list_screen.dart';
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

/// Height of one program row, and how many rows show before the list
/// scrolls.
const double programRowHeight = 58;
const double _rowGap = 6;
const int visibleProgramRows = 5;

/// A placed block being dragged, by its position in the file.
class _PlacedDrag {
  const _PlacedDrag(this.index);
  final int index;
}

/// 03 プログラム編集: the file's blocks in run order (five rows show, the
/// rest scroll) with the owned blocks right under them. Edits apply right
/// away; there is no separate save step.
class ProgramEditScreen extends StatefulWidget {
  const ProgramEditScreen({super.key, required this.file});
  final SavedFile file;

  @override
  State<ProgramEditScreen> createState() => _ProgramEditScreenState();
}

class _ProgramEditScreenState extends State<ProgramEditScreen> {
  BlockFilter _filter = BlockFilter.all;

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _rename(GameState game) async {
    final controller = TextEditingController(
      text: widget.file.name.replaceFirst(RegExp(r'\.prg$'), ''),
    );
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ファイル名'),
        content: TextField(
          key: const Key('rename-field'),
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(suffixText: '.prg'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル'),
          ),
          TextButton(
            key: const Key('rename-ok'),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (name != null) game.renameFile(widget.file, name);
  }

  Future<void> _delete() async {
    if (await confirmDeleteFile(context, widget.file) && mounted) {
      Navigator.of(context).pop();
    }
  }

  void _place(GameState game, CardKind c, {int? at}) {
    final err = game.addBlock(widget.file, c.type, level: c.level, at: at);
    if (err != null) _toast(err);
  }

  /// Something was dropped on row [i].
  void _drop(GameState game, Object data, int i) {
    final file = widget.file;
    final len = file.blockIds.length;
    switch (data) {
      case _PlacedDrag(:final index):
        // Onto another block: takes its place. Onto an empty row: goes last.
        game.moveBlock(file, index, i < len ? i : len - 1);
      case final CardKind c:
        _place(game, c, at: i < len ? i : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final file = widget.file;
    final hw = game.hardware;
    final cost = game.costOf(file);
    final over = game.isOverRam(file);
    final dps = estimateDps(game.toProgram(file), cpuSpeed: hw.cpuSpeed);
    return Scaffold(
      // The rename dialog's keyboard should not squash the editor.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, game),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          valueKey: const Key('ram-meter-value'),
                          valueText: '${gb(cost)} / ${gb(game.maxRamGb)}',
                          value: cost / game.maxRamGb,
                          color: over ? p.danger : null,
                          valueColor: over ? p.danger : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
                          over ? 'RAM超過のため実行できません' : '通常の敵・30秒平均（このファイル単体）',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: Fs.caption,
                            color: over ? p.danger : p.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _rows(game, file),
            Expanded(
              child: _OwnedPanel(
                game: game,
                filter: _filter,
                onFilter: (f) => setState(() => _filter = f),
                onAdd: (c) => _place(game, c),
              ),
            ),
          ],
        ),
      ),
      // Same ad space as the main tabs.
      bottomNavigationBar: AdSlot(showAd: !game.adsRemoved),
    );
  }

  /// Back button, the file name, and right after it rename (pen) and
  /// delete (bin).
  Widget _header(BuildContext context, GameState game) {
    final p = context.pal;
    Widget small(IconData icon, String tip, VoidCallback onTap, Color c) =>
        IconButton(
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: Icon(icon, size: 18, color: c),
          onPressed: onTap,
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: p.line, width: p.border),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: '戻る',
            onPressed: () => Navigator.of(context).pop(),
          ),
          Flexible(
            child: Text(
              widget.file.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: Fs.title,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 2),
          // Top right of the title.
          Transform.translate(
            offset: const Offset(0, -8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                small(
                  Icons.edit_outlined,
                  '名前を変更',
                  () => _rename(game),
                  p.muted,
                ),
                small(Icons.delete_outline, 'ファイルを削除', _delete, p.danger),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One row per SSD slot: the placed blocks, then empty slots. Five rows
  /// show; more scroll. Owned blocks dropped on a placed block go in its
  /// place (the rest move down), on an empty row at the end. Placed blocks
  /// can be dragged to another row, or out of the list to remove them.
  Widget _rows(GameState game, SavedFile file) {
    final slots = math.max(game.hardware.ssdBlocks, file.blockIds.length);
    const height =
        programRowHeight * visibleProgramRows +
        _rowGap * (visibleProgramRows - 1);
    // Dropping a placed block in the gaps between rows keeps it.
    return DragTarget<_PlacedDrag>(
      builder: (context, _, _) => SizedBox(
        height: height,
        child: ListView.builder(
          key: const Key('program-rows'),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: slots,
          itemExtent: programRowHeight + _rowGap,
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.only(bottom: _rowGap),
            child: DragTarget<Object>(
              key: Key('slot-$i'),
              onWillAcceptWithDetails: (d) =>
                  d.data is CardKind ||
                  (d.data is _PlacedDrag && (d.data as _PlacedDrag).index != i),
              onAcceptWithDetails: (d) => _drop(game, d.data, i),
              builder: (context, candidates, _) {
                final hover = candidates.isNotEmpty;
                if (i >= file.blockIds.length) {
                  return _EmptySlot(index: i, highlight: hover);
                }
                final b = game.block(file.blockIds[i]);
                Widget row({bool hover = false}) =>
                    _BlockRow(type: b.type, level: b.level, highlight: hover);
                return Row(
                  children: [
                    _RowNumber(i),
                    Expanded(
                      child: LongPressDraggable<_PlacedDrag>(
                        key: Key('placed-$i'),
                        data: _PlacedDrag(i),
                        delay: const Duration(milliseconds: 150),
                        // Let go outside the rows: the block comes off.
                        onDraggableCanceled: (_, _) {
                          if (i < file.blockIds.length) {
                            game.removeBlockAt(file, i);
                          }
                        },
                        feedback: Material(
                          type: MaterialType.transparency,
                          child: SizedBox(
                            width: MediaQuery.sizeOf(context).width - 80,
                            height: programRowHeight,
                            child: Theme(data: Theme.of(context), child: row()),
                          ),
                        ),
                        childWhenDragging: Opacity(opacity: 0.3, child: row()),
                        child: GestureDetector(
                          onTap: () =>
                              showBlockPopup(context, b.type, level: b.level),
                          child: row(hover: hover),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: '外す',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => game.removeBlockAt(file, i),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _RowNumber extends StatelessWidget {
  const _RowNumber(this.index);
  final int index;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 24,
    child: Text(
      (index + 1).toString().padLeft(2, '0'),
      style: TextStyle(fontSize: Fs.caption, color: context.pal.muted),
    ),
  );
}

/// An empty SSD slot, waiting for a dropped block.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.index, required this.highlight});
  final int index;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        _RowNumber(index),
        Expanded(
          child: Container(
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
        // Same width as the remove button of a placed row.
        const SizedBox(width: 40),
      ],
    );
  }
}

/// A placed block: tag, name and cost on the left, its effect in up to two
/// lines on the right.
class _BlockRow extends StatelessWidget {
  const _BlockRow({required this.type, this.level = 0, this.highlight = false});

  final BlockType type;
  final int level;

  /// A dragged block is over this row.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rare = p.rarity(rarityOf(type));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
          SizedBox(
            width: 104,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BlockTag(type),
                    const Spacer(),
                    Text(
                      '${gb(type.costGb)}GB',
                      style: TextStyle(color: p.muted, fontSize: Fs.caption),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  blockName(type, level),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: Fs.body,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              blockDescription(type),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.muted,
                fontSize: Fs.caption,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The owned blocks, right under the rows and filling the rest of the
/// screen. Drag one up onto a row to place it; tap for its effect (with a
/// button to add it at the end).
class _OwnedPanel extends StatelessWidget {
  const _OwnedPanel({
    required this.game,
    required this.filter,
    required this.onFilter,
    required this.onAdd,
  });

  final GameState game;
  final BlockFilter filter;
  final ValueChanged<BlockFilter> onFilter;
  final ValueChanged<CardKind> onAdd;

  static const double _chipHeight = 44;
  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final kinds = [
      for (final c in game.cardKinds)
        if (filter.matches(c.type)) c,
    ];
    return Container(
      key: const Key('owned-panel'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: p.navBar,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                '所持ブロック',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              // Scrolls sideways on narrow phones.
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: FilterChips<BlockFilter>(
                    options: BlockFilter.options,
                    selected: filter,
                    onSelected: onFilter,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: kinds.isEmpty
                ? Center(
                    child: Text(
                      'ブロックがありません',
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, box) {
                      // As many rows of chips as fit; the list scrolls
                      // sideways.
                      final rows = math.max(
                        1,
                        ((box.maxHeight + _gap) / (_chipHeight + _gap)).floor(),
                      );
                      return GridView.count(
                        key: const Key('owned-blocks'),
                        scrollDirection: Axis.horizontal,
                        crossAxisCount: rows,
                        mainAxisSpacing: _gap,
                        crossAxisSpacing: _gap,
                        childAspectRatio: _chipHeight / 170,
                        children: [
                          // Each fusion level is its own card.
                          for (final c in kinds) _draggable(context, c),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _draggable(BuildContext context, CardKind c) {
    final free = game.freeCountAt(c.type, c.level);
    Widget chip({VoidCallback? onTap}) => _OwnedChip(
      type: c.type,
      level: c.level,
      free: free,
      owned: game.ownedCountAt(c.type, c.level),
      onTap: onTap,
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
          height: _chipHeight,
          child: Theme(data: Theme.of(context), child: chip()),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: chip()),
      child: chip(
        onTap: () => showBlockPopup(
          context,
          c.type,
          level: c.level,
          actionLabel: free > 0 ? '末尾に追加' : null,
          action: free > 0 ? () => onAdd(c) : null,
        ),
      ),
    );
  }
}

class _OwnedChip extends StatelessWidget {
  const _OwnedChip({
    required this.type,
    this.level = 0,
    required this.free,
    required this.owned,
    this.onTap,
  });

  final BlockType type;
  final int level;
  final int free;
  final int owned;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final usable = free > 0;
    return InkWell(
      onTap: onTap,
      borderRadius: p.br,
      child: Container(
        width: 170,
        padding: const EdgeInsets.symmetric(horizontal: 8),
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
