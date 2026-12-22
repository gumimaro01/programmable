import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'guide.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../battle/dps.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'block_query.dart';
import 'device_case.dart';
import 'chip_card.dart';
import 'program_list_screen.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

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
  BlockQuery _query = const BlockQuery();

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
        title: Text(tr('ファイル名', 'File name')),
        content: TextField(
          key: const Key('rename-field'),
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(suffixText: '.prg'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('キャンセル', 'Cancel')),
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
    Sound.fx(err == null ? Sfx.drop : Sfx.error);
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
        Sound.fx(Sfx.drop);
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
    final dps = estimateDps(
      game.toProgram(file),
      cpuSpeed: hw.cpuSpeed,
      ramSticks: hw.ramCount,
    );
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
                          label: tr('SSD（チップ容量）', 'SSD (chip slots)'),
                          valueText:
                              '${file.blockIds.length} / ${hw.ssdBlocks}',
                          value: file.blockIds.length / hw.ssdBlocks,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Meter(
                          label: tr('RAM（GB）', 'RAM (GB)'),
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
                      Text(
                        tr('想定DPS', 'Est. DPS'),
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
                          over
                              ? tr('RAM超過のため実行できません', 'Over RAM, cannot run')
                              : tr(
                                  '通常の敵・30秒平均（このファイル単体）',
                                  'Normal enemy, 30s average (this file alone)',
                                ),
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
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  // Keep a full drag source visible on short screens.
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.max(0.0, box.maxHeight - 160),
                        ),
                        child: DeviceCase(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: _rows(game, file),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _OwnedPanel(
                          game: game,
                          file: file,
                          query: _query.copyWith(sort: game.editorSort),
                          onQuery: (q) {
                            setState(() => _query = q);
                            game.setEditorSort(q.sort);
                          },
                          onAdd: (c) => _place(game, c),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Back button, the file name, and rename (pen) and delete (bin) at the
  /// right end, level with the name.
  Widget _header(BuildContext context, GameState game) {
    final p = context.pal;
    Widget small(IconData icon, String tip, VoidCallback onTap, Color c) =>
        IconButton(
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          icon: Icon(icon, size: 20, color: c),
          onPressed: onTap,
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: p.line, width: p.border),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            key: const Key('editor-back'),
            tooltip: tr('戻る', 'Back'),
            onPressed: () {
              PracticeScope.done(context, 'editor-back');
              Navigator.of(context).pop();
            },
          ),
          Expanded(
            child: Text(
              widget.file.name,
              key: const Key('edit-file-name'),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: Fs.title,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Right end of the header, on the same line as the name.
          small(
            Icons.edit_outlined,
            tr('名前を変更', 'Rename'),
            () => _rename(game),
            p.muted,
          ),
          small(
            Icons.delete_outline,
            tr('ファイルを削除', 'Delete file'),
            _delete,
            p.danger,
          ),
          HelpButton([
            Tip(
              'program-rows',
              tr('実行順', 'Run order'),
              tr(
                '上から順に実行して繰り返します。セットしたチップをドラッグして順番を変えられます。',
                'Runs from the top and repeats. Drag placed chips to change the order.',
              ),
            ),
            Tip(
              'owned-panel',
              tr('セット方法', 'How to place'),
              tr(
                'チップを枠にドラッグするか、タップして末尾に追加します。合計GBがRAM容量に収まるようにします。',
                'Drag a chip into a slot, or tap to add it to the end. Keep the total GB within your RAM.',
              ),
            ),
            Tip(
              'estimated-dps',
              tr('推定DPS', 'Estimated DPS'),
              tr(
                '1秒あたりのダメージの目安です。チップの順番を変えて比べましょう。',
                'A guide to damage per second. Try different chip orders and compare.',
              ),
            ),
          ]),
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
          padding: EdgeInsets.zero,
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
                if (hover) {
                  final incoming = candidates.first;
                  final source = incoming is _PlacedDrag
                      ? game.block(file.blockIds[incoming.index])
                      : null;
                  final kind = incoming is CardKind
                      ? incoming
                      : (type: source!.type, level: source.level);
                  return Row(
                    children: [
                      _RowNumber(i, type: kind.type),
                      Expanded(
                        child: _Cartridge(
                          type: kind.type,
                          level: kind.level,
                          highlight: true,
                        ),
                      ),
                    ],
                  );
                }
                if (i >= file.blockIds.length) {
                  return _EmptySlot(index: i, highlight: false);
                }
                final b = game.block(file.blockIds[i]);
                return Row(
                  children: [
                    Expanded(
                      child: LongPressDraggable<_PlacedDrag>(
                        key: Key('placed-$i'),
                        data: _PlacedDrag(i),
                        maxSimultaneousDrags: 1,
                        dragAnchorStrategy: pointerDragAnchorStrategy,
                        delay: const Duration(milliseconds: 150),
                        // Let go outside the rows: the block comes off.
                        onDragStarted: () => Sound.fx(Sfx.dragStart),
                        onDraggableCanceled: (_, _) {
                          if (i < file.blockIds.length) {
                            game.removeBlockAt(file, i);
                            Sound.fx(Sfx.unequip);
                          }
                        },
                        feedback: _FloatingChip(type: b.type, level: b.level),
                        childWhenDragging: _EmptySlot(
                          index: i,
                          highlight: false,
                        ),
                        child: GestureDetector(
                          onTap: () =>
                              showBlockPopup(context, b.type, level: b.level),
                          child: Row(
                            children: [
                              _RowNumber(i, type: b.type),
                              Expanded(
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey(b.id),
                                  duration: Duration(
                                    milliseconds:
                                        MediaQuery.disableAnimationsOf(context)
                                        ? 0
                                        : 190,
                                  ),
                                  curve: Curves.easeOutCubic,
                                  tween: Tween(begin: 1, end: 0),
                                  builder: (_, v, child) => Transform.translate(
                                    offset: Offset(15 * v, 0),
                                    child: child,
                                  ),
                                  child: _Cartridge(
                                    type: b.type,
                                    level: b.level,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: tr('外す', 'Remove'),
                      icon: const Icon(
                        Icons.close,
                        size: 18,
                        color: Colors.white70,
                      ),
                      onPressed: () {
                        game.removeBlockAt(file, i);
                        Sound.fx(Sfx.unequip);
                      },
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
  const _RowNumber(this.index, {this.type});
  final int index;
  final BlockType? type;
  @override
  Widget build(BuildContext context) {
    final chip = type;
    return SizedBox(
      width: 65,
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              (index + 1).toString().padLeft(2, '0'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 32,
              child: Stack(
                alignment: Alignment.centerRight,
                children: [
                  Container(
                    width: 40,
                    height: 22,
                    decoration: BoxDecoration(
                      color: const Color(0xff090f16),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.white30),
                    ),
                  ),
                  if (chip != null)
                    TweenAnimationBuilder<double>(
                      key: ValueKey(chip),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, child) => Transform.translate(
                        offset: Offset(-9 * (1 - t), 0),
                        child: child,
                      ),
                      child: _InsertedChip(chip),
                    ),
                  Container(
                    width: 6,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Colors.black,
                          Color(0xff657387),
                          Color(0xff16212c),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsertedChip extends StatelessWidget {
  const _InsertedChip(this.chip);
  final BlockType chip;
  @override
  Widget build(BuildContext context) {
    final body = chipBodyColors[chip.category]!;
    return Container(
      width: 42,
      height: 26,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: context.pal.rarity(rarityOf(chip))),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(body, Colors.white, .55)!,
            body,
            Color.lerp(body, Colors.black, .48)!,
          ],
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black54, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: chip.secret ? Colors.white : Colors.black54,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Icon(
              chipGlyph(chip),
              color: chip.secret ? Colors.black : Colors.white,
              size: 16,
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (int i = 0; i < 5; i++)
                const ColoredBox(
                  color: Color(0xffffd880),
                  child: SizedBox(width: 9, height: 2),
                ),
            ],
          ),
        ],
      ),
    );
  }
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
              color: highlight
                  ? p.accent.withValues(alpha: 0.25)
                  : const Color(0xff101923),
              border: Border.all(
                color: highlight ? p.accent : p.line,
                width: highlight ? 2 : 1,
              ),
              borderRadius: p.br,
            ),
            child: Text(
              highlight ? tr('ここに配置', 'Place here') : tr('空き', 'Empty'),
              style: TextStyle(fontSize: Fs.caption, color: Colors.white70),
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
class _FloatingChip extends StatelessWidget {
  const _FloatingChip({required this.type, required this.level});
  final BlockType type;
  final int level;
  @override
  Widget build(BuildContext context) => FractionalTranslation(
    translation: const Offset(-.5, -1.16),
    child: Transform.rotate(
      angle: -.055,
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: 204,
          height: 56,
          child: _Cartridge(
            type: type,
            level: level,
            highlight: true,
            floating: true,
          ),
        ),
      ),
    ),
  );
}

/// The same physical cartridge appears in the tray, under the finger and in the device.
class _Cartridge extends StatelessWidget {
  const _Cartridge({
    required this.type,
    required this.level,
    this.highlight = false,
    this.floating = false,
    this.count,
  });
  final BlockType type;
  final int level;
  final bool highlight, floating;
  final String? count;
  @override
  Widget build(BuildContext context) {
    final rare = context.pal.rarity(type.rarity);
    final accent = highlight ? const Color(0xff73ffdf) : rare;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      padding: const EdgeInsets.fromLTRB(4, 2, 6, 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: accent, width: highlight ? 2 : 1),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(rare, Colors.white, .24)!,
            Color.lerp(rare, const Color(0xff142537), .76)!,
            const Color(0xff0b1220),
            const Color(0xff34415a),
          ],
          stops: const [0, .12, .87, 1],
        ),
        boxShadow: [
          BoxShadow(
            blurRadius: highlight ? 12 : 3,
            color: highlight ? accent.withValues(alpha: .6) : Colors.black54,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < 5; i++)
                Container(
                  height: 3,
                  width: 6,
                  margin: const EdgeInsets.symmetric(vertical: 1),
                  color: const Color(0xffffd67a),
                ),
            ],
          ),
          const SizedBox(width: 4),
          if (count != null || floating)
            Container(
              width: 27,
              height: 29,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: type.secret
                    ? Colors.white
                    : chipBodyColors[type.category],
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: Colors.white38),
              ),
              child: Icon(
                chipGlyph(type),
                size: 19,
                color: type.secret ? Colors.black : Colors.white,
              ),
            ),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            blockName(type, level),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${gb(type.costGb)}GB',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        ChipBadge(type),
                        const SizedBox(width: 4),
                        ChipBadge(type, rank: true),
                        if (count != null) ...[
                          const SizedBox(width: 7),
                          Text(
                            count!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (count == null) ...[
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                blockDescription(type, level),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.25,
                  color: Color(0xffd1dfef),
                ),
              ),
            ),
          ],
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
    required this.file,
    required this.query,
    required this.onQuery,
    required this.onAdd,
  });

  final GameState game;

  /// The file being edited. Chips used in other files can go in too.
  final SavedFile file;
  final BlockQuery query;
  final ValueChanged<BlockQuery> onQuery;
  final ValueChanged<CardKind> onAdd;

  static const double _chipHeight = 44;
  static const double _chipWidth = 170;
  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final kinds = query.apply(game, file: file);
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
              Text(
                tr('所持チップ', 'Your chips'),
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              // Scrolls sideways on narrow phones.
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: BlockQueryBar(
                    compact: true,
                    query: query,
                    onChanged: onQuery,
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
                      tr('チップがありません', 'No chips'),
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, box) {
                      // Chips keep a fixed size and sit in a grid: as many
                      // side by side as the width holds, and only as many
                      // rows as the chips need or the height fits. More
                      // chips than that scroll sideways.
                      final fitRows = math.max(
                        1,
                        ((box.maxHeight + _gap) / (_chipHeight + _gap)).floor(),
                      );
                      final columns = math.max(
                        1,
                        ((box.maxWidth + _gap) / (_chipWidth + _gap)).floor(),
                      );
                      final rows = math.min(
                        fitRows,
                        (kinds.length / columns).ceil(),
                      );
                      return Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          height: math.min(
                            box.maxHeight,
                            rows * _chipHeight + (rows - 1) * _gap,
                          ),
                          child: GridView(
                            key: const Key('owned-blocks'),
                            scrollDirection: Axis.horizontal,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: rows,
                                  mainAxisSpacing: _gap,
                                  crossAxisSpacing: _gap,
                                  mainAxisExtent: _chipWidth,
                                ),
                            children: [
                              // Each fusion level is its own card.
                              for (final c in kinds) _draggable(context, c),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _draggable(BuildContext context, CardKind c) {
    final free = game.placeableCount(file, c.type, level: c.level);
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
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: () => Sound.fx(Sfx.dragStart),
      onDraggableCanceled: (_, _) => Sound.fx(Sfx.cancel),
      feedback: _FloatingChip(type: c.type, level: c.level),
      childWhenDragging: Opacity(opacity: 0.4, child: chip()),
      child: chip(
        onTap: () {
          PracticeScope.done(context, 'owned-${c.type.name}-${c.level}');
          showBlockPopup(
            context,
            c.type,
            level: c.level,
            actionLabel: free > 0 ? tr('末尾に追加', 'Add to end') : null,
            action: free > 0 ? () => onAdd(c) : null,
          );
        },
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
    return InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: free > 0 ? 1 : .55,
        child: _Cartridge(
          type: type,
          level: level,
          count: free > 0 ? '$free/$owned' : tr('使用中', 'In use'),
        ),
      ),
    );
  }
}
