import 'package:flutter/material.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../game/parts.dart';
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
        ScreenHeader(title: 'カスタマイズ', trailing: goldText(game.gold)),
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
                        _spec('SSD容量', '${hw.ssdBlocks}ブロック'),
                        _spec('GPU', '—'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'HARD Lv${rig.board.level}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'パーツをタップで交換・取り外し、空きスロットをタップで装着',
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                    for (final kind in PartKind.values) ...[
                      const SizedBox(height: 10),
                      Text(
                        '${kind.label} スロット '
                        '${rig.fitted(kind).length}/${rig.board.slotsFor(kind)}',
                        style: const TextStyle(fontSize: Fs.body),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in rig.fitted(kind))
                            _SlotTile(
                              label: p.spec.label,
                              sub: p.spec.powerText,
                              filled: true,
                              onTap: () => _fittedActions(context, game, p),
                            ),
                          for (
                            var i = rig.fitted(kind).length;
                            i < rig.board.slotsFor(kind);
                            i++
                          )
                            _SlotTile(
                              label: '＋ 装着',
                              sub: '空き',
                              filled: false,
                              onTap: () => _pickSpare(context, game, kind),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '所持パーツ（未装着）',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              if (spares.isEmpty)
                Text(
                  'なし',
                  style: TextStyle(fontSize: Fs.body, color: p.muted),
                ),
              for (final p in spares)
                _SpareTile(
                  part: p,
                  error: rig.fitError(p),
                  onTap: () => _toast(context, game.fitPart(p)),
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

class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.label,
    required this.sub,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final String sub;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = filled ? p.onAccent : p.muted;
    return InkWell(
      onTap: onTap,
      borderRadius: p.br,
      child: Container(
        width: 120,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: filled ? p.accent : p.surface,
          border: Border.all(
            color: filled ? p.accent : p.line,
            width: p.border,
          ),
          borderRadius: p.br,
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: Fs.body,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              sub,
              style: TextStyle(color: fg, fontSize: Fs.caption),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpareTile extends StatelessWidget {
  const _SpareTile({
    required this.part,
    required this.error,
    required this.onTap,
  });

  final OwnedPart part;
  final String? error;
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
              Tag(part.spec.kind.label),
              const SizedBox(width: 8),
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
                      error ?? '${part.spec.powerText} ・ タップで装着',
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
