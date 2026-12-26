import 'package:flutter/material.dart';

import 'guide.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import 'file_icons.dart';
import 'file_info_screen.dart';
import 'program_edit_screen.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// 02 プログラムファイル一覧: the files as icons, three to a row. Tapping one
/// offers コード編集, ファイル情報編集, 複製 and 削除.
class ProgramListScreen extends StatelessWidget {
  const ProgramListScreen({super.key});

  static void _openEditor(BuildContext context, SavedFile f) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ProgramEditScreen(file: f)));
  }

  static Future<SavedFile?> _openInfo(BuildContext context, [SavedFile? f]) =>
      Navigator.of(context).push<SavedFile>(
        MaterialPageRoute(builder: (_) => FileInfoScreen(file: f)),
      );

  Future<void> _create(BuildContext context) async {
    final f = await _openInfo(context);
    if (f != null && context.mounted) _openEditor(context, f);
  }

  Future<void> _menu(BuildContext context, SavedFile f) async {
    final p = context.pal;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => CurveSafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  f.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: Fs.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ListTile(
                key: const Key('menu-edit-code'),
                leading: const Icon(Icons.code),
                title: Text(tr('コード編集', 'Edit code')),
                onTap: () {
                  PracticeScope.done(context, 'menu-edit-code');
                  Navigator.pop(ctx, 'code');
                },
              ),
              ListTile(
                key: const Key('menu-edit-info'),
                leading: const Icon(Icons.edit_outlined),
                title: Text(tr('ファイル情報編集', 'Edit file info')),
                onTap: () => Navigator.pop(ctx, 'info'),
              ),
              ListTile(
                key: const Key('menu-duplicate'),
                leading: const Icon(Icons.copy_outlined),
                title: Text(tr('複製', 'Duplicate')),
                onTap: () => Navigator.pop(ctx, 'duplicate'),
              ),
              ListTile(
                key: const Key('menu-delete'),
                leading: Icon(Icons.delete_outline, color: p.danger),
                title: Text(
                  tr('削除', 'Delete'),
                  style: TextStyle(color: p.danger),
                ),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'code':
        _openEditor(context, f);
      case 'info':
        await _openInfo(context, f);
      case 'duplicate':
        final copy = GameScope.of(context).duplicateFile(f);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(tr('${copy.name} を作成しました', 'Created ${copy.name}')),
            ),
          );
      case 'delete':
        await confirmDeleteFile(context, f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScreenHeader(
          title: tr('プログラムファイル', 'Program Files'),
          gold: game.gold,
          help: [
            Tip(
              'new-file',
              tr('ファイル作成', 'Create a file'),
              tr(
                '名前とアイコンを決めて作成します。実行ファイルはホームかカスタマイズから選べます。',
                'Pick a name and an icon to create it. Choose the file to run on Home or Customize.',
              ),
            ),
            if (game.files.isNotEmpty)
              Tip(
                'first-file',
                tr('プログラム編集', 'Edit programs'),
                tr(
                  'ファイルをタップするとコードの編集、名前・アイコンの変更、複製、削除ができます。',
                  'Tap a file to edit its code, change its name or icon, duplicate it, or delete it.',
                ),
              ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OutlinedButton(
                style: secondaryButton(),
                key: const Key('new-file'),
                onPressed: () => _create(context),
                child: Text(tr('＋ 新規プログラムファイル', '+ New program file')),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) => GridView.count(
                  key: const Key('file-grid'),
                  crossAxisCount: columnsFor(
                    box.maxWidth,
                    itemWidth: 125,
                    gap: 10,
                    min: 3,
                  ),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.82,
                  children: [
                    for (final f in game.files)
                      KeyedSubtree(
                        key: f == game.files.first
                            ? const Key('first-file')
                            : null,
                        child: _FileTile(
                          key: ObjectKey(f),
                          file: f,
                          onTap: () {
                            PracticeScope.done(context, 'first-file');
                            _menu(context, f);
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  '別のファイルで使っているチップも、ほかのファイルで使えます'
                      '（1つのファイルに同じチップを複数入れるには所持枚数分必要です）。'
                      '赤枠のファイルはRAM超過のため実行できません',
                  'Chips used in one file can also be used in other files '
                      '(one file needs as many copies as it holds). '
                      'Files with a red frame are over RAM and cannot run',
                ),
                style: TextStyle(fontSize: Fs.caption, color: p.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Asks before deleting [f]. Returns whether it was deleted.
Future<bool> confirmDeleteFile(BuildContext context, SavedFile f) async {
  final p = context.pal;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('ファイルを削除', 'Delete file')),
      content: Text(tr('${f.name} を削除しますか？', 'Delete ${f.name}?')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('キャンセル', 'Cancel')),
        ),
        TextButton(
          key: const Key('confirm-delete'),
          style: TextButton.styleFrom(foregroundColor: p.danger),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('削除', 'Delete')),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  GameScope.of(context).deleteFile(f);
  return true;
}

/// One file in the grid: its icon, name and RAM use. Red frame when the
/// file needs more RAM than fitted (it can't be run).
class _FileTile extends StatelessWidget {
  const _FileTile({super.key, required this.file, required this.onTap});
  final SavedFile file;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final selected = game.selectedProgram == file;
    final over = game.isOverRam(file);
    return InkWell(
      onTap: onTap,
      borderRadius: p.br,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
        decoration: BoxDecoration(
          color: p.surface,
          border: Border.all(
            color: over ? p.danger : p.line,
            width: over ? p.border + 1.5 : p.border,
          ),
          borderRadius: p.br,
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    fileIconOf(file.icon),
                    size: 40,
                    color: fileColorOf(file.color, p.accent),
                  ),
                  if (selected) Positioned(top: 0, right: 0, child: Tag('SET')),
                ],
              ),
            ),
            Text(
              file.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: Fs.caption,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              file.note.isEmpty ? ' ' : trData(file.note),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: Fs.caption, color: p.muted),
            ),
            Text(
              '${gb(game.costOf(file))}/${gb(game.maxRamGb)}GB',
              key: Key('file-ram-${game.files.indexOf(file)}'),
              style: TextStyle(
                fontSize: Fs.caption,
                color: over ? p.danger : p.muted,
                fontWeight: over ? FontWeight.bold : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
