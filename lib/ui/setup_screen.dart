import 'package:flutter/material.dart';

import 'guide.dart';

import '../battle/hardware.dart';
import '../battle/presets.dart';
import '../battle/program.dart';
import '../game/catalog.dart';
import 'battle_screen.dart';
import 'widgets.dart';

/// Prototype-only screen: pick a program file and CPU speed, then start.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _selected = 0;
  double _cpu = Hardware.initial.cpuSpeed;

  /// Debug-only CPU choices so the speed formula can be checked by eye.
  static const _cpuChoices = [1.0, 1.2, 1.5, 2.0];

  Hardware get _hardware => Hardware(
    cpuSpeed: _cpu,
    ramGb: Hardware.initial.ramGb,
    ssdBlocks: Hardware.initial.ssdBlocks,
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final hw = _hardware;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Align(
              alignment: Alignment.centerRight,
              child: HelpButton([
                Tip(
                  'debug-cpu',
                  '動作テスト',
                  '処理速度とサンプルを選んで試します。デバッグ実行では報酬はありません。',
                ),
              ]),
            ),
            const Center(
              child: Text(
                'PROGRAMMABLE',
                style: TextStyle(
                  fontSize: Fs.heading,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Center(
              child: Text(
                'バトルループ プロトタイプ',
                style: TextStyle(fontSize: Fs.body, color: p.muted),
              ),
            ),
            const SizedBox(height: 16),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CPU 処理速度（デバッグ用）',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    key: const Key('debug-cpu'),
                    spacing: 8,
                    children: [
                      for (final c in _cpuChoices)
                        ChoiceChip(
                          label: Text('${c.toStringAsFixed(1)}x'),
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            color: _cpu == c ? p.onAccent : p.ink,
                          ),
                          selected: _cpu == c,
                          onSelected: (_) => setState(() => _cpu = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'RAM ${hw.totalRamGb}GB ・ SSD容量 ${hw.ssdBlocks}チップ',
                    style: TextStyle(fontSize: Fs.body, color: p.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '実行するファイル',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < presetPrograms.length; i++) ...[
              _FileTile(
                file: presetPrograms[i],
                hardware: hw,
                selected: i == _selected,
                onTap: () => setState(() => _selected = i),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            FilledButton(
              style: primaryButton(),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BattleScreen(
                      hardware: hw,
                      files: [presetPrograms[_selected]],
                    ),
                  ),
                );
              },
              child: const Text('バトル開始'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({
    required this.file,
    required this.hardware,
    required this.selected,
    required this.onTap,
  });

  final ProgramFile file;
  final Hardware hardware;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final errors = file.validate(
      ssdBlocks: hardware.ssdBlocks,
      ramGb: hardware.totalRamGb,
    );
    return InkWell(
      onTap: onTap,
      borderRadius: p.br,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? p.track : p.surface,
          border: Border.all(
            color: selected ? p.accent : p.line,
            width: selected ? p.border + 1.5 : p.border,
          ),
          borderRadius: p.br,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  file.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  '${file.blocks.length}/${hardware.ssdBlocks}チップ ・ '
                  '${file.totalCostGb.toStringAsFixed(0)}/${hardware.totalRamGb.toStringAsFixed(0)}GB',
                  style: TextStyle(fontSize: Fs.caption, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                for (var i = 0; i < file.blocks.length; i++)
                  blockName(file.blocks[i], file.levelAt(i)),
              ].join(' → '),
              style: const TextStyle(fontSize: Fs.body),
            ),
            if (errors.isNotEmpty)
              Text(
                errors.join(' / '),
                style: TextStyle(fontSize: Fs.caption, color: p.danger),
              ),
          ],
        ),
      ),
    );
  }
}
