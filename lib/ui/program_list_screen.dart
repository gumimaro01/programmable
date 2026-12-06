import 'package:flutter/material.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import 'program_edit_screen.dart';
import 'widgets.dart';

/// 02 プログラムファイル一覧: pick a file or make a new one.
class ProgramListScreen extends StatelessWidget {
  const ProgramListScreen({super.key});

  void _open(BuildContext context, SavedFile f) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ProgramEditScreen(file: f)));
  }

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(title: 'プログラムファイル', trailing: goldText(game.gold)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'ファイルを選んで編集、または新規作成',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: secondaryButton(),
                onPressed: () => _open(context, game.createFile()),
                child: const Text('＋ 新規プログラムファイル'),
              ),
              const SizedBox(height: 12),
              for (final f in game.files) ...[
                _FileCard(file: f, onTap: () => _open(context, f)),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              const Text(
                '1つのファイルで使ったコードブロックは他のファイルでは使えません'
                '（重複所持分は別ファイルに入れられます）',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FileCard extends StatelessWidget {
  const _FileCard({required this.file, required this.onTap});
  final SavedFile file;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final ram = game.ramSlotOf(file);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Panel(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (file.note.isNotEmpty)
                    Text(
                      file.note,
                      style: const TextStyle(fontSize: 11, color: muted),
                    ),
                  Text(
                    '${file.blockIds.length}/${game.hardware.ssdBlocks}ブロック ・ '
                    '${gb(game.costOf(file))}/${gb(game.maxRamGb)}GB',
                    style: const TextStyle(fontSize: 11, color: muted),
                  ),
                  if (ram != null) ...[
                    const SizedBox(height: 4),
                    Tag('実行中 RAM${ram + 1}'),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: muted),
          ],
        ),
      ),
    );
  }
}
