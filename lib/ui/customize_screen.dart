import 'package:flutter/material.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../game/parts.dart';
import 'part_icons.dart';
import 'device_case.dart';
import 'parts_shop_screen.dart';
import 'widgets.dart';

/// 05 カスタマイズ: fit parts to the HARD, pick which file each RAM runs,
/// and open the parts shop.
class CustomizeScreen extends StatelessWidget {
  const CustomizeScreen({super.key});

  static void _toast(BuildContext context, String? message) {
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Bottom sheet listing spare parts of [kind] to fit (or swap in).
  static Future<void> _pickSpare(
    BuildContext context,
    GameState game,
    PartKind kind, {
    OwnedPart? replacing,
  }) async {
    final picked = await showModalBottomSheet<OwnedPart>(
      context: context,
      builder: (ctx) {
        final pal = ctx.pal;
        final spares = game.rig.spare(kind);
        return CurveSafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                replacing == null
                    ? '${kind.label}を装着'
                    : '${replacing.spec.label}と交換',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (spares.isEmpty)
                Text(
                  '未装着のパーツがありません。パーツショップで購入できます',
                  style: TextStyle(fontSize: Fs.body, color: pal.muted),
                ),
              for (final p in spares)
                _SpareTile(
                  part: p,
                  error: game.rig.fitError(p, replacing: replacing),
                  onTap: () => Navigator.pop(ctx, p),
                ),
            ],
          ),
        );
      },
    );
    if (picked != null && context.mounted) {
      _toast(context, game.fitPart(picked, replacing: replacing));
    }
  }

  /// Bottom sheet for a fitted part: swap or remove.
  static Future<void> _fittedActions(
    BuildContext context,
    GameState game,
    OwnedPart part,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) {
        final removeError = game.rig.removeError(part);
        return CurveSafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  part.spec.label,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('${part.spec.detail} ・ ${part.spec.powerText}'),
              ),
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: const Text('交換'),
                onTap: () => Navigator.pop(ctx, 'swap'),
              ),
              ListTile(
                leading: const Icon(Icons.close),
                title: const Text('外す'),
                subtitle: removeError == null ? null : Text(removeError),
                enabled: removeError == null,
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
            ],
          ),
        );
      },
    );
    if (!context.mounted) return;
    if (action == 'swap') {
      await _pickSpare(context, game, part.spec.kind, replacing: part);
    } else if (action == 'remove') {
      _toast(context, game.removePart(part));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final hw = game.hardware;
    final rig = game.rig;
    final spares = [for (final k in PartKind.values) ...rig.spare(k)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(title: 'カスタマイズ', gold: game.gold),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Meter(
                      label: 'SPEC 消費電力',
                      valueText: '${game.powerUsed}W / ${game.powerLimit}W',
                      value: game.powerUsed / game.powerLimit,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _spec('CPU', '${hw.cpuSpeed.toStringAsFixed(1)}x'),
                        _spec('RAM', '${gb(hw.totalRamGb)}GB'),
                        _spec('SSD容量', '${hw.ssdBlocks}チップ'),
                        _spec('GPU', '—'),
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
              const SizedBox(height: 8),
              Text(
                '長押しで同じ種類の枠へドラッグして装着・交換。所持パーツに戻すと取り外せます。タップでも操作できます。',
                style: TextStyle(fontSize: Fs.caption, color: p.muted),
              ),
              const SizedBox(height: 12),
              const Text(
                '所持パーツ（未装着）',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              DragTarget<OwnedPart>(
                key: const Key('spare-drop'),
                onWillAcceptWithDetails: (d) => rig.isFitted(d.data),
                onAcceptWithDetails: (d) =>
                    _toast(context, game.removePart(d.data)),
                builder: (context, candidates, _) => Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: candidates.isEmpty
                      ? EdgeInsets.zero
                      : const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: p.br,
                    border: candidates.isEmpty
                        ? null
                        : Border.all(color: p.accent, width: p.border + 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (candidates.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'ここで離すと取り外し',
                            style: TextStyle(
                              fontSize: Fs.caption,
                              color: p.accent,
                            ),
                          ),
                        ),
                      if (spares.isEmpty)
                        Text(
                          'なし',
                          style: TextStyle(fontSize: Fs.body, color: p.muted),
                        ),
                      for (final sp in spares)
                        _dragPart(context, sp, _spareTile(context, game, sp)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'RAMで実行するファイル',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'RAMは合計 ${gb(hw.totalRamGb)}GB を共有'
                '（使用中 ${gb(game.ramUsedGb())}GB）',
                style: TextStyle(fontSize: Fs.body, color: p.muted),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < hw.ramCount; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: Text(
                          'RAM${i + 1} ${gb(hw.ramGb[i])}GB',
                          style: const TextStyle(fontSize: Fs.body),
                        ),
                      ),
                      Expanded(
                        child: DropdownButton<SavedFile?>(
                          isExpanded: true,
                          value: game.ramAssignment[i],
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('（空き）'),
                            ),
                            // A file over the RAM can't be picked.
                            for (final f in game.files)
                              DropdownMenuItem(
                                value: f,
                                enabled: !game.isOverRam(f),
                                child: Text(
                                  game.isOverRam(f)
                                      ? '${f.name}（RAM超過）'
                                      : f.name,
                                  style: game.isOverRam(f)
                                      ? TextStyle(color: context.pal.danger)
                                      : null,
                                ),
                              ),
                          ],
                          onChanged: (f) =>
                              _toast(context, game.assignRam(i, f)),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                style: secondaryButton(),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PartsShopScreen()),
                ),
                child: const Text('パーツショップへ'),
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
          '${kind.label} スロット ${rig.fitted(kind).length}/${rig.board.slotsFor(kind)}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        for (final p in rig.fitted(kind))
          _Slot(
            key: Key('slot-${kind.name}-${p.id}'),
            game: game,
            kind: kind,
            part: p,
            onTap: () => _fittedActions(context, game, p),
            onDrop: (d) => _toast(
              context,
              rig.isFitted(d)
                  ? game.swapFitted(d, p)
                  : game.fitPart(d, replacing: p),
            ),
          ),
        for (var i = rig.fitted(kind).length; i < rig.board.slotsFor(kind); i++)
          _Slot(
            key: Key('slot-${kind.name}-empty-$i'),
            game: game,
            kind: kind,
            onTap: () => _pickSpare(context, game, kind),
            onDrop: (d) => _toast(context, game.fitPart(d)),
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

/// A spare part in the list. When its slots are full it can still be
/// dragged onto a fitted part to swap; a tap swaps it with the only fitted
/// one (CPU, 電源) or lists the fitted ones to pick from.
Widget _spareTile(BuildContext context, GameState game, OwnedPart sp) {
  final rig = game.rig;
  final kind = sp.spec.kind;
  final fitted = rig.fitted(kind);
  final full = fitted.length >= rig.board.slotsFor(kind);
  if (!full) {
    return _SpareTile(
      key: Key('spare-${sp.id}'),
      part: sp,
      error: rig.fitError(sp),
      onTap: () => CustomizeScreen._toast(context, game.fitPart(sp)),
    );
  }
  final swapError = [for (final f in fitted) rig.fitError(sp, replacing: f)]
      .every((e) => e != null);
  return _SpareTile(
    key: Key('spare-${sp.id}'),
    part: sp,
    error: swapError ? rig.fitError(sp, replacing: fitted.first) : null,
    hint: '${sp.spec.powerText} ・ 装着中の${kind.label}へドラッグで入れ替え',
    onTap: () => fitted.length == 1
        ? CustomizeScreen._toast(
            context,
            game.fitPart(sp, replacing: fitted.single),
          )
        : CustomizeScreen._toast(
            context,
            '${kind.label}スロットが空いていません。装着中の${kind.label}へドラッグで入れ替えできます',
          ),
  );
}

/// Wraps [child] so a long press picks up [part] to drag onto a slot (or,
/// for a fitted part, onto the spare list to take it off).
Widget _dragPart(BuildContext context, OwnedPart part, Widget child) => Builder(
  builder: (inner) {
    final scroll = EdgeDraggingAutoScroller(
      Scrollable.of(inner),
      velocityScalar: 10,
    );
    return LongPressDraggable<OwnedPart>(
      onDragUpdate: (details) => scroll.startAutoScrollIfNecessary(
        Rect.fromCenter(center: details.globalPosition, width: 2, height: 80),
      ),
      onDragEnd: (_) => scroll.stopAutoScroll(),
      onDraggableCanceled: (_, _) => scroll.stopAutoScroll(),
      onDragCompleted: scroll.stopAutoScroll,
      data: part,
      delay: const Duration(milliseconds: 150),
      hapticFeedbackOnStart: true,
      feedback: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context),
          child: Opacity(opacity: 0.9, child: _DragFeedback(part: part)),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: child),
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
          PartIcon(part.spec.kind, size: 40),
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

/// A slot on the HARD: shows the fitted part (draggable) or '装着する', and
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
  });

  final GameState game;
  final PartKind kind;
  final OwnedPart? part;
  final VoidCallback onTap;
  final void Function(OwnedPart dropped) onDrop;

  String? _dropError(OwnedPart d) {
    final rig = game.rig;
    if (rig.isFitted(d)) {
      return part == null ? '装着済み' : null; // fitted onto fitted: swap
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
          label: fitted?.spec.label ?? '装着する',
          sub: fitted?.spec.powerText ?? '空き',
          filled: fitted != null,
          hover: hover == null ? null : _dropError(hover) == null,
          onTap: onTap,
        );
        return fitted == null ? tile : _dragPart(context, fitted, tile);
      },
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({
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
      PartKind.psu => const Color(0xffffc772),
    };
    final frame = switch (hover) {
      true => const Color(0xff68ffb1),
      false => const Color(0xffff647c),
      null => filled ? tint.withValues(alpha: .72) : Colors.white38,
    };
    final large = kind == PartKind.cpu;
    final icon = PartIcon(kind, size: large ? 52 : 32);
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
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: error == null ? p.surface : p.track,
            border: Border.all(
              color: error == null ? p.line : p.track,
              width: p.border,
            ),
            borderRadius: p.br,
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1016),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: PartIcon(part.spec.kind, size: 44),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      part.spec.label,
                      style: const TextStyle(
                        fontSize: Fs.body,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      error ?? hint ?? '${part.spec.powerText} ・ タップかドラッグで装着',
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                  ],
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
            child: Row(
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
