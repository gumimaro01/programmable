import 'package:flutter/material.dart';

import '../audio/sound.dart';

import 'guide.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../game/parts.dart';
import 'part_icons.dart';
import 'device_case.dart';

import 'widgets.dart';
import '../l10n/l10n.dart';

const _powerTint = Color(0xffffc772);

class CustomizeScreen extends StatefulWidget {
  const CustomizeScreen({super.key});
  @override
  State<CustomizeScreen> createState() => _CustomizeScreenState();
}

class _CustomizeScreenState extends State<CustomizeScreen> {
  PartKind? _kind;
  OwnedPart? _replacing;
  String? _slot;
  void _select(String id, {PartKind? kind, OwnedPart? part}) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    if (_slot == id) {
      _close();
      return;
    }
    setState(() {
      _slot = id;
      _kind = kind;
      _replacing = part;
    });
  }

  void _close() => setState(() {
    _slot = null;
    _kind = null;
    _replacing = null;
  });

  /// [removing] picks the sound when it works: fitted or taken off.
  void _finish(String? error, {bool removing = false}) {
    Sound.fx(
      error != null
          ? Sfx.error
          : removing
          ? Sfx.unequip
          : Sfx.equip,
    );
    if (error != null) {
      _toast(context, error);
    } else {
      _close();
    }
  }

  static void _toast(BuildContext context, String? message) {
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _tray(GameState game) {
    final kind = _kind;
    final program = _slot == 'program';
    final target = _replacing;
    final p = context.pal;
    final spares = kind == null ? <OwnedPart>[] : game.rig.spare(kind);
    final title = program
        ? tr('プログラム', 'Program')
        : tr('所持 ${kind!.label}', 'Owned ${kind.label}');
    return Material(
      color: p.surface,
      elevation: 8,
      child: Container(
        key: const Key('equipment-tray'),
        padding: const EdgeInsets.fromLTRB(7, 0, 7, 6),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.accent, width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _close,
                  tooltip: tr('閉じる', 'Close'),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
            if (target != null && game.rig.removeError(target) == null)
              TextButton(
                onPressed: () =>
                    _finish(game.removePart(target), removing: true),
                child: Text(tr('外す', 'Remove')),
              ),
            if (program && game.selectedProgram != null)
              TextButton(
                onPressed: () =>
                    _finish(game.selectProgram(null), removing: true),
                child: Text(tr('解除', 'Unset')),
              ),
            if (program)
              Text(
                tr('合計 ${gb(game.maxRamGb)}GB', 'Total ${gb(game.maxRamGb)}GB'),
              ),
            if (program)
              Expanded(
                child: ListView(
                  primary: false,
                  children: [
                    if (game.files.isEmpty)
                      Text(
                        tr(
                          'プログラム画面でファイルを作成してください。',
                          'Create a file on the Program screen.',
                        ),
                      ),
                    for (final file in game.files)
                      ListTile(
                        key: file == game.files.first
                            ? const Key('practice-file')
                            : ObjectKey(file),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(file.name),
                        trailing: Text(
                          '${gb(game.costOf(file))}GB',
                          style: const TextStyle(fontSize: 11),
                        ),
                        subtitle: game.isOverRam(file)
                            ? Text(
                                tr("RAM超過", 'Over RAM'),
                                style: TextStyle(color: p.danger),
                              )
                            : game.selectedProgram == file
                            ? Text(tr('セット済み', 'Set'))
                            : null,
                        selected: game.selectedProgram == file,
                        onTap: () {
                          _finish(game.selectProgram(file));
                          PracticeScope.done(context, 'practice-file');
                        },
                      ),
                  ],
                ),
              )
            else
              Expanded(
                child: DragTarget<OwnedPart>(
                  key: const Key('spare-drop'),
                  onWillAcceptWithDetails: (d) => game.rig.isFitted(d.data),
                  onAcceptWithDetails: (d) =>
                      _finish(game.removePart(d.data), removing: true),
                  builder: (context, candidates, _) => Container(
                    color: candidates.isEmpty
                        ? null
                        : p.accent.withValues(alpha: .16),
                    child: spares.isEmpty
                        ? Align(
                            heightFactor: 1,
                            child: Text(
                              candidates.isNotEmpty
                                  ? tr('ここで離すと取り外し', 'Drop here to remove')
                                  : tr(
                                      '予備がありません。ショップで購入できます。',
                                      'No spares. You can buy them in the Shop.',
                                    ),
                              style: TextStyle(fontSize: 12, color: p.muted),
                            ),
                          )
                        : ListView(
                            shrinkWrap: true,
                            primary: false,
                            children: [
                              for (final sp in spares)
                                _dragPart(
                                  sp,
                                  _SpareTile(
                                    key: Key('spare-${sp.id}'),
                                    part: sp,
                                    error: game.rig.fitError(
                                      sp,
                                      replacing: target,
                                    ),
                                    hint: tr(
                                      '${sp.spec.powerText} ・ アイコンをドラッグ、またはタップで${target == null ? '装着' : '交換'}',
                                      '${sp.spec.powerText} · Drag the icon, or tap to ${target == null ? 'fit' : 'swap'}',
                                    ),
                                    onTap: () => _finish(
                                      game.fitPart(sp, replacing: target),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _programSlot(GameState game) {
    final file = game.selectedProgram;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xff0b1623),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('プログラムセット', 'Program'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                'RAM ${gb(game.ramUsedGb())} / ${gb(game.maxRamGb)}GB',
                style: const TextStyle(color: Color(0xff95cfe9), fontSize: 11),
              ),
            ],
          ),

          Builder(
            builder: (ctx) => Padding(
              padding: const EdgeInsets.only(top: 6),
              child: InkWell(
                key: const Key('program-slot-0'),
                onTap: () {
                  _select('program');
                  PracticeScope.done(context, 'program-slot-0');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xff132637),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _slot == 'program'
                          ? const Color(0xff78ffd8)
                          : Colors.white24,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'PRG',
                        style: const TextStyle(
                          color: Color(0xff70eac9),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        file == null ? Icons.add : Icons.description_outlined,
                        color: Colors.white70,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          file?.name ?? tr('プログラムを選択', 'Select a program'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (file != null)
                        Text(
                          '${gb(game.costOf(file))}GB',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      const Icon(
                        Icons.expand_more,
                        color: Colors.white60,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final hw = game.hardware;
    final rig = game.rig;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(
          title: tr('カスタマイズ', 'Customize'),
          gold: game.gold,
          help: [
            Tip(
              'spec-power',
              tr('消費電力', 'Power draw'),
              tr(
                'オレンジのバーは使用中の電力です。上限を超える場合は電源を交換します。',
                'The orange bar is the power in use. To go over the limit, swap the PSU.',
              ),
            ),
            Tip(
              'system-board',
              tr('パーツを装着', 'Fit parts'),
              tr(
                'CPUは処理速度、RAMは合計容量、SSDはセット枠を決めます。GPUの枠があれば、GPUは攻撃力を上げます。枠をタップし、反対側の一覧からドラッグして交換します。',
                'The CPU sets the speed, RAM the total capacity and the SSD the chip slots. A GPU, once there is a slot, raises attack power. Tap a slot, then drag from the list on the other side to swap.',
              ),
            ),
            Tip(
              'program-slot-0',
              tr('プログラム', 'Program'),
              tr(
                'ここからデバイスにセットするファイルを1本選べます。',
                'Pick the one file the device runs here.',
              ),
            ),
            Tip(
              'power-bay',
              tr('電源', 'PSU'),
              tr(
                '電源の容量が全パーツの消費電力の上限です。足りない時はショップで大きい電源を購入します。',
                'The PSU capacity caps the power of all parts. Buy a bigger one in the Shop when it runs short.',
              ),
            ),
          ],
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Meter(
                          key: const Key('spec-power'),
                          label: tr('SPEC 消費電力', 'SPEC Power'),
                          color: _powerTint,
                          valueText: '${game.powerUsed}W / ${game.powerLimit}W',
                          value: game.powerUsed / game.powerLimit,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _spec('CPU', '${hw.cpuSpeed.toStringAsFixed(1)}x'),
                            _spec('RAM', '${gb(hw.totalRamGb)}GB'),
                            _spec(
                              tr('SSD容量', 'SSD'),
                              tr('${hw.ssdBlocks}チップ', '${hw.ssdBlocks} chips'),
                            ),
                            _spec(
                              tr('GPU攻撃力', 'GPU Attack'),
                              hw.gpuPower > 1
                                  ? '×${hw.gpuPower.toStringAsFixed(1)}'
                                  : '—',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DeviceCase(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.memory,
                                color: Color(0xff6beac7),
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'HARD Lv${rig.board.level}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'SYSTEM BOARD',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          CustomPaint(
                            key: const Key('system-board'),
                            painter: const CircuitBoard(),
                            child: Padding(
                              padding: const EdgeInsets.all(9),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      children: [
                                        _bank(context, game, PartKind.cpu),
                                        if (rig.board.gpuSlots > 0) ...[
                                          const SizedBox(height: 9),
                                          _bank(context, game, PartKind.gpu),
                                        ],
                                        const SizedBox(height: 9),
                                        _bank(context, game, PartKind.ssd),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    child: Column(
                                      children: [
                                        _bank(context, game, PartKind.ram),
                                        if (rig.board.ramSlots == 2)
                                          const _CoolingFins(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _programSlot(game),
                          const SizedBox(height: 8),
                          Container(
                            key: const Key('power-bay'),
                            padding: const EdgeInsets.fromLTRB(10, 5, 10, 8),
                            decoration: BoxDecoration(
                              color: const Color(0xff10151e),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: _bank(context, game, PartKind.psu),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (_slot != null)
                Align(
                  alignment: _kind == PartKind.ram
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: .48,
                    heightFactor: 1,
                    child: _tray(game),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bank(BuildContext context, GameState game, PartKind kind) {
    final rig = game.rig;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            '${kind.label} スロット ${rig.fitted(kind).length}/${rig.board.slotsFor(kind)}',
            '${kind.label} slots ${rig.fitted(kind).length}/${rig.board.slotsFor(kind)}',
          ),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < rig.board.slotsFor(kind); i++)
          Builder(
            builder: (ctx) {
              final part = rig.fitted(kind).elementAtOrNull(i);
              final id = "slot-${kind.name}-${part?.id ?? 'empty-$i'}";
              return _Slot(
                key: Key(id),
                game: game,
                kind: kind,
                part: part,
                selected: _slot == id,
                onTap: () => _select(id, kind: kind, part: part),
                onDrop: (d) => _finish(
                  rig.isFitted(d) && part != null
                      ? game.swapFitted(d, part)
                      : game.fitPart(d, replacing: part),
                ),
              );
            },
          ),
      ],
    );
  }

  static Widget _spec(String label, String value) => Builder(
    builder: (context) {
      final p = context.pal;
      return Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: Fs.caption, color: p.muted),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: Fs.title,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      );
    },
  );
}

// Keep the board stationary while
// crossing the independent tray and board scroll views.
Widget _dragPart(OwnedPart part, Widget child, {bool immediate = false}) =>
    Builder(
      builder: (context) {
        final feedback = Material(
          type: MaterialType.transparency,
          child: Theme(
            data: Theme.of(context),
            child: FractionalTranslation(
              translation: const Offset(-.5, -1.1),
              child: _DragFeedback(part: part),
            ),
          ),
        );
        final ghost = Opacity(opacity: .35, child: child);
        if (immediate) {
          return Draggable<OwnedPart>(
            data: part,
            onDragStarted: () => Sound.fx(Sfx.dragStart),
            onDraggableCanceled: (_, _) => Sound.fx(Sfx.cancel),
            maxSimultaneousDrags: 1,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: feedback,
            childWhenDragging: ghost,
            child: child,
          );
        }
        return LongPressDraggable<OwnedPart>(
          data: part,
          onDragStarted: () => Sound.fx(Sfx.dragStart),
          onDraggableCanceled: (_, _) => Sound.fx(Sfx.cancel),
          maxSimultaneousDrags: 1,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: feedback,
          childWhenDragging: ghost,
          delay: const Duration(milliseconds: 150),
          child: child,
        );
      },
    );

/// What follows the finger while a part is dragged.
class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.part});
  final OwnedPart part;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border.all(color: p.accent, width: p.border + 1),
        borderRadius: p.br,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 12),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PartIcon(part.spec.kind, spec: part.spec, size: 40),
          const SizedBox(width: 8),
          Text(
            part.spec.label,
            style: const TextStyle(
              fontSize: Fs.body,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// A slot on the HARD: shows the fitted part (draggable) or tr('装着する', 'Fit'), and
/// takes a part of its kind dropped on it. The frame turns the accent
/// colour when the drop would work, red when it would not.
class _Slot extends StatelessWidget {
  const _Slot({
    super.key,
    required this.game,
    required this.kind,
    this.part,
    required this.onTap,
    required this.onDrop,
    required this.selected,
  });

  final GameState game;
  final PartKind kind;
  final OwnedPart? part;
  final VoidCallback onTap;
  final void Function(OwnedPart dropped) onDrop;
  final bool selected;

  String? _dropError(OwnedPart d) {
    final rig = game.rig;
    if (rig.isFitted(d)) {
      return part == null
          ? tr('装着済み', 'Fitted')
          : null; // fitted onto fitted: swap
    }
    return rig.fitError(d, replacing: part);
  }

  @override
  Widget build(BuildContext context) {
    final fitted = part;
    return DragTarget<OwnedPart>(
      onWillAcceptWithDetails: (d) =>
          d.data.spec.kind == kind && d.data.id != fitted?.id,
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, candidates, _) {
        final hover = candidates.whereType<OwnedPart>().firstOrNull;
        final tile = _SlotTile(
          kind: kind,
          spec: fitted?.spec,
          label: fitted?.spec.label ?? tr('装着する', 'Fit'),
          sub: fitted?.spec.powerText ?? tr('空き', 'Empty'),
          filled: fitted != null,
          hover: hover == null
              ? (selected ? true : null)
              : _dropError(hover) == null,
          onTap: onTap,
        );
        return fitted == null ? tile : _dragPart(fitted, tile);
      },
    );
  }
}

class _SlotTile extends StatelessWidget {
  final PartSpec? spec;
  const _SlotTile({
    required this.spec,
    required this.kind,
    required this.label,
    required this.sub,
    required this.filled,
    required this.onTap,
    this.hover,
  });

  final PartKind kind;
  final String label;
  final String sub;
  final bool filled;
  final VoidCallback onTap;

  /// A part is dragged over: true when dropping it would work, false when
  /// not, null when nothing is over.
  final bool? hover;

  @override
  Widget build(BuildContext context) {
    final tint = switch (kind) {
      PartKind.cpu => const Color(0xff66dcff),
      PartKind.ram => const Color(0xff6ee9bc),
      PartKind.ssd => const Color(0xffc6afff),
      PartKind.psu => _powerTint,
      PartKind.gpu => const Color(0xffff7ab8),
    };
    final frame = switch (hover) {
      true => const Color(0xff68ffb1),
      false => const Color(0xffff647c),
      null => filled ? tint.withValues(alpha: .72) : Colors.white38,
    };
    final large = kind == PartKind.cpu;
    final icon = PartIcon(kind, spec: spec, size: large ? 52 : 32);
    final labels = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: large
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        Text(
          sub,
          style: TextStyle(color: filled ? tint : Colors.white60, fontSize: 10),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(
                  const Color(0xff0c151d),
                  frame,
                  hover != null
                      ? .45
                      : filled
                      ? .22
                      : .02,
                )!,
                const Color(0xff08121b),
              ],
            ),
            border: Border.all(color: frame, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: hover != null ? frame : Colors.black54,
                blurRadius: hover != null ? 7 : 2,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: large
              ? Column(
                  children: [
                    Opacity(opacity: filled ? 1 : .4, child: icon),
                    labels,
                  ],
                )
              : Row(
                  children: [
                    Opacity(opacity: filled ? 1 : .4, child: icon),
                    const SizedBox(width: 4),
                    Expanded(child: labels),
                    if (kind == PartKind.psu) ...[
                      for (int i = 0; i < 8; i++)
                        Container(
                          width: 3,
                          height: 26,
                          margin: const EdgeInsets.only(left: 4),
                          color: Colors.white12,
                        ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _SpareTile extends StatelessWidget {
  const _SpareTile({
    super.key,
    required this.part,
    required this.error,
    required this.onTap,
    this.hint,
  });

  final OwnedPart part;
  final String? error;

  /// Line shown under the name when there is no error.
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: p.br,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: error == null ? p.surface : p.track,
            border: Border.all(
              color: error == null ? p.line : p.track,
              width: p.border,
            ),
            borderRadius: p.br,
          ),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1016),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _dragPart(
                  part,
                  SizedBox.expand(
                    key: Key('drag-handle-${part.id}'),
                    child: Center(
                      child: PartIcon(
                        part.spec.kind,
                        spec: part.spec,
                        size: 44,
                      ),
                    ),
                  ),
                  immediate: true,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                part.spec.model,
                style: TextStyle(
                  color: p.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Text(
                part.spec.label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                error ?? hint ?? part.spec.powerText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: error == null ? p.muted : p.danger,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Passive heatsink occupies the unpopulated lower bank on the starter board.
class _CoolingFins extends StatelessWidget {
  const _CoolingFins();
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Row(
        children: [
          const Spacer(),
          for (int i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Column(
                children: [
                  for (int j = 0; j < 3; j++)
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xffadb7c2),
                        border: Border.all(
                          width: 2,
                          color: const Color(0xff24323e),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Container(
            height: 40,
            padding: const EdgeInsets.all(3),
            color: const Color(0xff071722),
            child: Column(
              children: [
                for (int i = 0; i < 9; i++)
                  Container(
                    width: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xff798a97), Color(0xff1d303d)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    ),
  );
}
