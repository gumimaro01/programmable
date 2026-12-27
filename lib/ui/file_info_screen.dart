import 'package:flutter/material.dart';

import 'guide.dart';

import '../game/game_state.dart';
import 'file_icons.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// New file / ファイル情報編集: name (required), description, icon and icon
/// colour. With [file], edits that file; without, makes a new one and
/// returns it.
class FileInfoScreen extends StatefulWidget {
  const FileInfoScreen({super.key, this.file});
  final SavedFile? file;

  @override
  State<FileInfoScreen> createState() => _FileInfoScreenState();
}

class _FileInfoScreenState extends State<FileInfoScreen> {
  late final TextEditingController _name;
  late final TextEditingController _note;
  late String _icon;
  late int _color;
  bool _showError = false;

  bool get _isNew => widget.file == null;

  /// The tutorial fills in the name, so that no keyboard gets in the way.
  late final bool _practice = PracticeScope.active(context);

  @override
  void initState() {
    super.initState();
    final f = widget.file;
    _name = TextEditingController(
      text: f == null
          ? (_practice ? 'main' : '')
          : f.name.replaceFirst(RegExp(r'\.prg$'), ''),
    );
    _note = TextEditingController(text: trData(f?.note ?? ''));
    _icon = f?.icon ?? defaultFileIcon;
    _color = f?.color ?? 0;
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _showError = true);
      return;
    }
    final game = GameScope.of(context);
    final f = widget.file;
    if (f == null) {
      final created = game.createFile(
        name: _name.text,
        note: _note.text,
        icon: _icon,
        color: _color,
      );
      PracticeScope.done(context, 'file-info-save');
      Navigator.of(context).pop(created);
    } else {
      game.updateFileInfo(
        f,
        name: _name.text,
        note: _note.text,
        icon: _icon,
        color: _color,
      );
      Navigator.of(context).pop(f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final tint = fileColorOf(_color, p.accent);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: tr('戻る', 'Back'),
                onPressed: () => Navigator.of(context).pop(),
              ),
              help: [
                Tip(
                  'file-name',
                  tr('ファイル名', 'File name'),
                  tr(
                    '見分けやすい名前を入力し、下の一覧でアイコンと色を選びます。',
                    'Enter a name that is easy to tell apart, then pick an icon and color below.',
                  ),
                ),
                Tip(
                  'file-info-save',
                  tr('保存', 'Save'),
                  tr(
                    'このボタンでファイルの情報を確定します。',
                    'This button saves the file info.',
                  ),
                ),
              ],
              title: _isNew
                  ? tr('新規プログラムファイル', 'New program file')
                  : tr('ファイル情報編集', 'Edit file info'),
            ),
            Expanded(
              child: ListView(
                key: const Key('file-info-list'),
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: Icon(
                      fileIconOf(_icon),
                      key: const Key('file-info-preview'),
                      size: 56,
                      color: tint,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _label(context, tr('名前（必須）', 'Name (required)')),
                  TextField(
                    key: const Key('file-name'),
                    controller: _name,
                    autofocus: _isNew && !_practice,
                    maxLength: maxFileName,
                    decoration: InputDecoration(
                      hintText: game.nextFileName().replaceFirst('.prg', ''),
                      suffixText: '.prg',
                      errorText: _showError
                          ? tr('名前を入力してください', 'Please enter a name')
                          : null,
                    ),
                    onChanged: (_) {
                      if (_showError) setState(() => _showError = false);
                    },
                  ),
                  const SizedBox(height: 8),
                  _label(context, tr('説明', 'Description')),
                  TextField(
                    key: const Key('file-note'),
                    controller: _note,
                    maxLength: 40,
                    decoration: InputDecoration(
                      hintText: tr('例: ボス用', 'e.g. For bosses'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _label(context, tr('色', 'Color')),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (var i = 0; i < fileColors.length; i++)
                        _ColorDot(
                          key: Key('file-color-$i'),
                          color: fileColorOf(i, p.accent),
                          selected: i == _color,
                          onTap: () => setState(() => _color = i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _label(
                        context,
                        tr(
                          'アイコン選択（${fileIcons.length}種類）',
                          'Icon (${fileIcons.length} kinds)',
                        ),
                      ),
                      const Spacer(),
                      Text(
                        tr('タップして選択', 'Tap to select'),
                        style: TextStyle(fontSize: Fs.caption, color: p.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: p.surface,
                      border: Border.all(color: p.line),
                      borderRadius: p.br,
                    ),
                    child: LayoutBuilder(
                      builder: (context, box) => GridView.count(
                        key: const Key('file-icon-grid'),
                        crossAxisCount: columnsFor(
                          box.maxWidth,
                          itemWidth: 62,
                          gap: 4,
                          min: 6,
                        ),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                        children: [
                          for (final e in fileIcons.entries)
                            _IconCell(
                              key: Key('file-icon-${e.key}'),
                              icon: e.value,
                              selected: e.key == _icon,
                              tint: tint,
                              onTap: () => setState(() => _icon = e.key),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: FilledButton(
                key: const Key('file-info-save'),
                style: primaryButton(),
                onPressed: _save,
                child: Text(_isNew ? tr('作成', 'Create') : tr('保存', 'Save')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _label(BuildContext context, String text) => Text(
    text,
    style: const TextStyle(fontSize: Fs.body, fontWeight: FontWeight.bold),
  );
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(
            color: selected ? p.ink : Colors.transparent,
            width: 3,
          ),
        ),
        child: selected ? Icon(Icons.check, size: 18, color: p.surface) : null,
      ),
    );
  }
}

class _IconCell extends StatelessWidget {
  const _IconCell({
    super.key,
    required this.icon,
    required this.selected,
    required this.tint,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: p.br,
      child: Container(
        decoration: selected
            ? BoxDecoration(
                border: Border.all(color: p.ink, width: 2.5),
                borderRadius: p.br,
              )
            : null,
        child: Icon(icon, size: 26, color: selected ? tint : p.ink),
      ),
    );
  }
}
