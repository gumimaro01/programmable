import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import 'guide.dart';

import '../audio/sound.dart';
import '../battle/blocks.dart';
import '../battle/boost.dart';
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

/// A placed block being dragged, by its id: its position can change while it
/// is in the air (undo with another finger).
class _PlacedDrag {
  const _PlacedDrag(this.id);
  final int id;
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
  final _rowsKey = GlobalKey<_ProgramRowsState>();

  /// Block layouts before each edit made on this screen, and the ones taken
  /// back by undo. Both are gone once the screen closes.
  final List<FileLayout> _undo = [];
  final List<FileLayout> _redo = [];

  /// Every change to the blocks goes through here so that it can be undone.
  void _edit(GameState game, VoidCallback change) {
    final before = game.layoutOf(widget.file);
    change();
    if (listEquals(before.blockIds, widget.file.blockIds)) return;
    setState(() {
      _undo.add(before);
      _redo.clear();
    });
  }

  /// Takes the last layout off [from], and leaves the current one on [to].
  void _step(GameState game, List<FileLayout> from, List<FileLayout> to) {
    final now = game.layoutOf(widget.file);
    final next = from.last;
    setState(() {
      from.removeLast();
      to.add(now);
    });
    game.restoreLayout(widget.file, next);
    Sound.fx(Sfx.drop);
    // Show the row that changed if it is scrolled out of view.
    final a = now.blockIds, b = next.blockIds;
    var i = 0;
    while (i < a.length && i < b.length && a[i] == b[i]) {
      i++;
    }
    _rowsKey.currentState?.reveal(i);
  }

  void _remove(GameState game, int id) {
    final i = widget.file.blockIds.indexOf(id);
    if (i < 0) return;
    _edit(game, () => game.removeBlockAt(widget.file, i));
    Sound.fx(Sfx.unequip);
  }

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
    String? err;
    _edit(
      game,
      () => err = game.addBlock(widget.file, c.type, level: c.level, at: at),
    );
    Sound.fx(err == null ? Sfx.drop : Sfx.error);
    if (err case final e?) _toast(e);
  }

  /// Something was dropped on row [i], or outside the rows (null): a placed
  /// block comes off, an owned one goes back.
  void _drop(GameState game, Object data, int? i) {
    if (i == null) {
      if (data case _PlacedDrag(:final id)) {
        _remove(game, id);
      } else {
        Sound.fx(Sfx.cancel);
      }
      return;
    }
    final file = widget.file;
    final len = file.blockIds.length;
    switch (data) {
      case _PlacedDrag(:final id):
        final from = file.blockIds.indexOf(id);
        if (from < 0) return;
        // Onto another block: takes its place. Onto an empty row: goes last.
        _edit(game, () => game.moveBlock(file, from, i < len ? i : len - 1));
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
      gpuPower: hw.gpuPower,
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
                      _historyButton(
                        const Key('edit-undo'),
                        Icons.undo,
                        tr('元に戻す', 'Undo'),
                        _undo.isEmpty ? null : () => _step(game, _undo, _redo),
                      ),
                      const SizedBox(width: 6),
                      _historyButton(
                        const Key('edit-redo'),
                        Icons.redo,
                        tr('やり直す', 'Redo'),
                        _redo.isEmpty ? null : () => _step(game, _redo, _undo),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Meter(
                          label: tr('SSD（チップ）', 'SSD (chips)'),
                          valueText:
                              '${file.blockIds.length} / ${hw.ssdBlocks}',
                          value: file.blockIds.length / hw.ssdBlocks,
                        ),
                      ),
                      const SizedBox(width: 12),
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
                        dps < 10000 ? dps.toStringAsFixed(1) : shortNumber(dps),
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
                              : tr('通常の敵・30秒平均', 'Normal enemy, 30s average'),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: Fs.caption,
                            color: over ? p.danger : p.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _BoostSwitch(game),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  // One target for the rows and the owned chips: the rows
                  // also take a chip held a little below them.
                  // Keep a full drag source visible on short screens.
                  final column = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.max(0.0, box.maxHeight - 160),
                        ),
                        child: DeviceCase(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: _ProgramRows(
                              key: _rowsKey,
                              game: game,
                              file: file,
                              boosts: game.boostTotalsOn
                                  ? rowBoosts(game.toProgram(file))
                                  : const [],
                              onRemove: (id) => _remove(game, id),
                            ),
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
                  return DragTarget<Object>(
                    onWillAcceptWithDetails: (d) =>
                        d.data is CardKind || d.data is _PlacedDrag,
                    onMove: (d) =>
                        _rowsKey.currentState?.hold(d.data, d.offset),
                    onLeave: (_) => _rowsKey.currentState?.letGo(),
                    onAcceptWithDetails: (d) {
                      final rows = _rowsKey.currentState!;
                      rows.hold(d.data, d.offset);
                      _drop(game, d.data, rows.letGo());
                    },
                    builder: (_, _, _) => column,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyButton(
    Key key,
    IconData icon,
    String tip,
    VoidCallback? onTap,
  ) {
    final p = context.pal;
    return IconButton(
      key: key,
      tooltip: tip,
      style: IconButton.styleFrom(
        padding: EdgeInsets.zero,
        fixedSize: const Size(42, 38),
        minimumSize: const Size(42, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: p.accent,
        disabledForegroundColor: p.muted.withValues(alpha: .45),
        side: BorderSide(color: p.line),
        shape: RoundedRectangleBorder(borderRadius: p.br),
      ),
      icon: Icon(icon, size: 22),
      onPressed: onTap,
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
                '1秒あたりのダメージの目安です。このファイルだけを動かした時の、通常の敵への30秒平均です。チップの順番を変えて比べましょう。',
                'A guide to damage per second: this file alone against a normal enemy, over 30 seconds. Try different chip orders and compare.',
              ),
            ),
            Tip(
              'boost-totals',
              tr('次の攻撃の倍率', 'Boosts for the next attack'),
              tr(
                '重ねがけの合計を行の左に出します。稲妻は威力、重なった四角はヒット数、早送りは処理速度です。明るい枠は、その攻撃にかかる倍率です。',
                'Shows on the left what stacked chips add up to: the bolt is power, the layers are hits and the arrows are speed. A bright frame marks what an attack gets.',
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// One row per SSD slot: the placed blocks, then empty slots. Five rows
/// show; more scroll, also while a chip is held near the top or bottom edge.
/// Owned blocks dropped on a placed block go in its place (the rest move
/// down), on an empty row at the end. Placed blocks can be dragged to another
/// row, or out of the list to remove them.
class _ProgramRows extends StatefulWidget {
  const _ProgramRows({
    super.key,
    required this.game,
    required this.file,
    required this.boosts,
    required this.onRemove,
  });

  final GameState game;
  final SavedFile file;

  /// What is saved up for the next attack at every row; empty while the
  /// player has the totals switched off.
  final List<RowBoost> boosts;

  /// The X of a block, or a drag that ended outside the rows.
  final ValueChanged<int> onRemove;

  @override
  State<_ProgramRows> createState() => _ProgramRowsState();
}

class _ProgramRowsState extends State<_ProgramRows>
    with SingleTickerProviderStateMixin {
  static const double _extent = programRowHeight + _rowGap;

  /// How close to an edge a held chip starts the scroll, the wait before it
  /// starts (so that a chip on its way in from the tray does not set it off),
  /// and the speed in px/s at the inner and outer end of that zone.
  static const double _edge = 44;
  static const Duration _edgeDelay = Duration(milliseconds: 300);
  static const double _minSpeed = 90;
  static const double _maxSpeed = 520;

  /// How far below the rows a finger still counts as on the last visible
  /// one. The held chip is drawn above the finger, so with the chip at the
  /// bottom edge the finger is already past it. Ends above the owned chips.
  static const double _below = 56;

  final _scroll = ScrollController();
  late final Ticker _ticker = createTicker(_tick);

  /// Last frame that scrolled; null until [_edgeDelay] is over.
  Duration? _lastTick;

  /// Where the finger holding a chip is, from the top of the visible rows.
  /// Null when it is not over them.
  double? _dragY;

  /// The chip held over the rows: a [CardKind] or a [_PlacedDrag].
  Object? _held;

  /// The row under the held chip.
  int? _hover;

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int get _slots =>
      math.max(widget.game.hardware.ssdBlocks, widget.file.blockIds.length);

  /// Every row makes room for the totals as soon as one of them has any.
  bool get _wide => widget.boosts.any((b) => !b.shown.isEmpty);

  /// Scrolls just far enough to show row [i].
  void reveal(int i) {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final top = math.min(i, _slots - 1) * _extent;
    final low = math.min(top, top + _extent - pos.viewportDimension);
    final target = math.min(
      math.max(math.max(low, 0.0), math.min(top, pos.pixels)),
      pos.maxScrollExtent,
    );
    if ((target - pos.pixels).abs() < 1) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Scroll speed for a chip held at [y]: 0 away from the edges, negative
  /// (up) near the top.
  double _speedAt(double y) {
    final height = _scroll.position.viewportDimension;
    final edge = math.min(_edge, height / 4);
    double speed(double depth) =>
        _minSpeed + (_maxSpeed - _minSpeed) * (depth / edge).clamp(0.0, 1.0);
    if (y < edge) return -speed(edge - y);
    if (y > height - edge) {
      // Speeds up all the way down through the strip below the rows.
      return speed((y - (height - edge)) * edge / (edge + _below));
    }
    return 0;
  }

  /// [data] is held at [global]. The row comes from the position and the
  /// scroll offset, because the rows can move under a finger that is still.
  void hold(Object data, Offset global) {
    final box = context.findRenderObject()! as RenderBox;
    final y = box.globalToLocal(global).dy;
    if (y > box.size.height + _below) {
      letGo();
      return;
    }
    _dragY = y;
    if (_held != data) setState(() => _held = data);
    _updateHover();
    if (_speedAt(y) == 0) {
      _stopScroll();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _updateHover() {
    final y = _dragY!.clamp(0.0, _scroll.position.viewportDimension - 1);
    final i = ((y + _scroll.offset) / _extent).floor().clamp(0, _slots - 1);
    if (i != _hover) setState(() => _hover = i);
  }

  void _stopScroll() {
    _ticker.stop();
    _lastTick = null;
  }

  /// The chip left the rows or was dropped. Returns the row it was over.
  int? letGo() {
    _stopScroll();
    final row = _hover;
    _dragY = null;
    if (row != null) {
      setState(() {
        _hover = null;
        _held = null;
      });
    }
    return row;
  }

  void _tick(Duration elapsed) {
    if (elapsed < _edgeDelay) return;
    final last = _lastTick ?? elapsed;
    _lastTick = elapsed;
    final pos = _scroll.position;
    final dt = (elapsed - last).inMicroseconds / Duration.microsecondsPerSecond;
    final to = (pos.pixels + _speedAt(_dragY!) * dt).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if (to == pos.pixels) return;
    _scroll.jumpTo(to);
    _updateHover();
  }

  @override
  Widget build(BuildContext context) {
    const height =
        programRowHeight * visibleProgramRows +
        _rowGap * (visibleProgramRows - 1);
    return SizedBox(
      height: height,
      child: ListView.builder(
        key: const Key('program-rows'),
        controller: _scroll,
        padding: EdgeInsets.zero,
        // Every row stays built, so the row a chip was picked up from still
        // shows as empty when it scrolls out of view and back.
        scrollCacheExtent: ScrollCacheExtent.pixels(_slots * _extent),
        itemCount: _slots,
        itemExtent: _extent,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: _rowGap),
          child: KeyedSubtree(
            key: Key('slot-$i'),
            child: _row(context, i, i == _hover ? _held : null),
          ),
        ),
      ),
    );
  }

  /// Row [i], with the chip held over it ([incoming]) if there is one.
  Widget _row(BuildContext context, int i, Object? incoming) {
    final game = widget.game;
    final file = widget.file;
    final id = i < file.blockIds.length ? file.blockIds[i] : null;
    final kind = switch (incoming) {
      final CardKind c => c,
      // Back over its own row: nothing would change.
      _PlacedDrag(id: final held) when held != id => (
        type: game.block(held).type,
        level: game.block(held).level,
      ),
      _ => null,
    };
    if (kind != null) {
      return Row(
        children: [
          _RowNumber(i, type: kind.type, wide: _wide),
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
    if (id == null) {
      return _EmptySlot(index: i, highlight: false, wide: _wide);
    }
    final b = game.block(id);
    return Row(
      children: [
        Expanded(
          child: LongPressDraggable<_PlacedDrag>(
            key: Key('placed-$i'),
            data: _PlacedDrag(id),
            maxSimultaneousDrags: 1,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            delay: const Duration(milliseconds: 150),
            // Let go outside the rows: the block comes off.
            onDragStarted: () => Sound.fx(Sfx.dragStart),
            onDraggableCanceled: (_, _) => widget.onRemove(id),
            feedback: _FloatingChip(type: b.type, level: b.level),
            childWhenDragging: _EmptySlot(
              index: i,
              highlight: false,
              wide: _wide,
            ),
            child: GestureDetector(
              onTap: () => showBlockPopup(context, b.type, level: b.level),
              child: Row(
                children: [
                  _RowNumber(
                    i,
                    type: b.type,
                    boost: i < widget.boosts.length ? widget.boosts[i] : null,
                    wide: _wide,
                  ),
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(b.id),
                      duration: Duration(
                        milliseconds: MediaQuery.disableAnimationsOf(context)
                            ? 0
                            : 190,
                      ),
                      curve: Curves.easeOutCubic,
                      tween: Tween(begin: 1, end: 0),
                      builder: (_, v, child) => Transform.translate(
                        offset: Offset(15 * v, 0),
                        child: child,
                      ),
                      child: _Cartridge(type: b.type, level: b.level),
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
          icon: const Icon(Icons.close, size: 18, color: Colors.white70),
          onPressed: () => widget.onRemove(id),
        ),
      ],
    );
  }
}

/// 倍率: shows or hides the totals for the next attack ([_BoostTotals]).
class _BoostSwitch extends StatelessWidget {
  const _BoostSwitch(this.game);
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final on = game.boostTotalsOn;
    return OutlinedButton.icon(
      key: const Key('boost-totals'),
      style: OutlinedButton.styleFrom(
        foregroundColor: on ? p.accent : p.muted,
        side: BorderSide(color: on ? p.accent : p.line),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(
          fontFamily: appFont,
          fontSize: Fs.caption,
          fontWeight: FontWeight.bold,
        ),
      ),
      onPressed: () {
        Sound.fx(Sfx.toggle);
        game.setBoostTotalsOn(!on);
      },
      icon: Icon(on ? Icons.visibility : Icons.visibility_off, size: 16),
      label: Text(tr('倍率', 'Boosts')),
    );
  }
}

/// What the next attack is multiplied by at one row: power, hits and speed,
/// each as an icon and a number.
class _BoostTotals extends StatelessWidget {
  const _BoostTotals(this.row);
  final RowBoost row;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final RowBoost(:shown, :total) = row;
    final lines = [
      if (shown.power != 0)
        (
          icon: Icons.bolt,
          name: tr('威力', 'Power'),
          times: total.powerTimes,
          upTo: row.upTo,
          color: const Color(0xffffb46b),
        ),
      if (shown.extraHits != 0)
        (
          icon: Icons.layers,
          name: tr('ヒット数', 'Hits'),
          times: total.hitTimes,
          upTo: false,
          color: const Color(0xff7fdcff),
        ),
      if (shown.speed != 0)
        (
          icon: Icons.fast_forward,
          name: tr('処理速度', 'Speed'),
          times: total.speedTimes,
          upTo: false,
          color: const Color(0xff9df0a8),
        ),
    ];
    final size = switch (lines.length) {
      1 => 18.0,
      2 => 16.0,
      _ => 13.0,
    };
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: row.lands
            ? Color.lerp(const Color(0xff0a1018), p.accent, .16)
            : const Color(0xff0a1018),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: row.lands ? p.accent : Colors.white24,
          width: row.lands ? 1.6 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            // A long number gets smaller on its own.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Icon(
                    line.icon,
                    size: size - 2,
                    color: line.color,
                    semanticLabel: line.name,
                  ),
                  if (line.upTo)
                    Text(
                      tr('最大', 'max'),
                      style: TextStyle(fontSize: 9, color: line.color),
                    ),
                  Text(
                    timesNumber(line.times),
                    style: TextStyle(
                      fontSize: size,
                      height: 1.15,
                      fontWeight: FontWeight.bold,
                      color: line.color,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RowNumber extends StatelessWidget {
  const _RowNumber(this.index, {this.type, this.boost, this.wide = false});
  final int index;
  final BlockType? type;

  /// Shown in place of the plugged-in chip, if the row has a part in it.
  final RowBoost? boost;

  /// Leaves room for the totals, on every row alike.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final chip = type;
    final saved = boost;
    if (saved != null && !saved.shown.isEmpty) {
      return SizedBox(
        width: _wideWidth(context),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _number(),
                  if (saved.carried)
                    const Icon(Icons.refresh, size: 13, color: Colors.white),
                ],
              ),
            ),
            Expanded(
              child: SizedBox.expand(
                key: Key('boost-$index'),
                child: _BoostTotals(saved),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      width: wide ? _wideWidth(context) : 65,
      child: Row(
        children: [
          SizedBox(width: 20, child: _number()),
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

  /// Narrow phones need the room for the chip's name.
  static double _wideWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 360 ? 74 : 86;

  Widget _number() => Text(
    (index + 1).toString().padLeft(2, '0'),
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.bold,
      color: Colors.white,
    ),
  );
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
  const _EmptySlot({
    required this.index,
    required this.highlight,
    this.wide = false,
  });
  final int index;
  final bool highlight, wide;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        _RowNumber(index, wide: wide),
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
                            blockName(type, level, short: true),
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
                blockSummary(type, level),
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
