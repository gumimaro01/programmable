import 'package:flutter/material.dart';

import '../battle/balance.dart';

import 'guide.dart';

import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../services/services.dart';
import '../services/transfer_service.dart';
import 'widgets.dart';

/// Data transfer by ID (引き継ぎ, spec on Notion, 5.7).

/// Draft notice about saving and transfer (spec 5.7, 【案】; the owner
/// rewrites the final wording).
const dataNotice =
    'ゲームのデータはこの端末に保存されます。端末の紛失・故障、アプリの削除などでデータが消えた場合、'
    '事前に引き継ぎの操作をしていないと復元できません。お問い合わせいただいても、運営ではデータを戻すことができません。\n'
    '機種変更のときは、設定 →「引き継ぎ」で表示される引き継ぎ ID を、コピーやメモで必ず控えてください。'
    'ID を知っている人は誰でもデータを引き継げるので、人に見せないでください。\n'
    'ゲームの進行データは、iPhone と Android の間でも引き継げます。\n'
    '広告除去の購入は、同じ Apple ID／Google アカウントでサインインし、設定 →「購入を復元」から戻せます。'
    'ゲームの進行データとは別に扱われ、iPhone と Android の間では引き継げません。';

/// 引き継ぎ button: confirm, upload, then lock this device on the ID
/// screen. Upload failures leave the device unlocked.
Future<void> startTransfer(BuildContext context, GameState game) async {
  final messenger = ScaffoldMessenger.of(context);
  final limit = game.transferUploadError();
  if (limit != null) {
    messenger.showSnackBar(SnackBar(content: Text(limit)));
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('引き継ぎを開始しますか？'),
      content: const Text(
        '開始すると、この端末のデータをサーバーに保存し、引き継ぎ ID を表示します。\n'
        'これ以降、引き継ぎが終わるまでこの端末ではゲームを操作できなくなります。',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('いいえ'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('はい'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final transfer = ServicesScope.of(context).transfer;
  final id = newTransferId();
  try {
    await transfer.upload(id, game.toJson(forTransfer: true));
  } on TransferException {
    messenger.showSnackBar(const SnackBar(content: Text('通信できませんでした')));
    return;
  }
  game.beginTransfer(id);
}

/// Shown instead of the whole app while an upload waits for its new
/// device. Nothing else can be opened from here; it comes back after the
/// app restarts too.
class TransferLockScreen extends StatefulWidget {
  const TransferLockScreen({super.key});

  @override
  State<TransferLockScreen> createState() => _TransferLockScreenState();
}

class _TransferLockScreenState extends State<TransferLockScreen> {
  final _cancelId = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    // Check once on open; it only finishes if the server answers.
    WidgetsBinding.instance.addPostFrameCallback((_) => _check(quiet: true));
  }

  @override
  void dispose() {
    _cancelId.dispose();
    super.dispose();
  }

  Future<void> _check({bool quiet = false}) async {
    final game = GameScope.of(context);
    final id = game.pendingTransferId;
    if (id == null) return;
    setState(() => _busy = true);
    TransferUpload? upload;
    var failed = false;
    try {
      upload = await ServicesScope.of(context).transfer.fetch(id);
    } on TransferException {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!quiet) {
        _message = failed ? '通信できませんでした' : 'まだ引き継がれていません';
      }
    });
    if (failed || upload != null) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('引き継ぎが完了しました'),
        content: const Text('この端末のデータは消去されます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    game.finishTransferAway();
  }

  /// この端末に戻す: only the same ID unlocks, and the upload is deleted
  /// so no other device can use it.
  Future<void> _cancel() async {
    final game = GameScope.of(context);
    final id = game.pendingTransferId;
    if (normalizeTransferId(_cancelId.text) != id || id == null) {
      setState(() => _message = 'ID が違います');
      return;
    }
    setState(() => _busy = true);
    try {
      await ServicesScope.of(context).transfer.delete(id);
    } on TransferException {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = '通信できませんでした';
        });
      }
      return;
    }
    game.cancelTransfer();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final game = GameScope.of(context);
    final id = game.pendingTransferId ?? '';
    final local = !ServicesScope.of(context).transfer.isRemote;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ScreenHeader(
                title: '引き継ぎ',
                help: [
                  Tip(
                    'transferId',
                    '引き継ぎID',
                    'コピーして新端末の設定から入力します。他の人には共有しないでください。',
                  ),
                ],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      '引き継ぎ ID',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Panel(
                      child: Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              id,
                              key: const Key('transferId'),
                              style: const TextStyle(
                                fontSize: Fs.heading,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'コピー',
                            icon: const Icon(Icons.copy),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: id));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('コピーしました')),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '新しい端末でアプリを入れ、設定の「ID を入力して引き継ぐ」にこの ID を入力してください。\n'
                      'この ID は人に見せないでください。\n'
                      'ID をメモに控えてください。\n'
                      '引き継ぎが終わるまで、この端末ではゲームを操作できません。',
                      style: TextStyle(fontSize: Fs.body),
                    ),
                    if (local) ...[
                      const SizedBox(height: 8),
                      Text(
                        '（仮）サーバーが未設定のため、データはこのアプリの中にだけ保存されています。',
                        style: TextStyle(fontSize: Fs.caption, color: p.danger),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      style: primaryButton(),
                      onPressed: _busy ? null : _check,
                      child: const Text('引き継ぎが終わったか確認'),
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _message!,
                        style: TextStyle(fontSize: Fs.body, color: p.danger),
                      ),
                    ],
                    const SizedBox(height: 24),
                    const Text(
                      'この端末に戻す',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '同じ ID を入力すると、この端末で続きから遊べます。'
                      'その ID は使えなくなり、別の端末では引き継げません。',
                      style: TextStyle(fontSize: Fs.caption, color: p.muted),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('cancelTransferField'),
                      controller: _cancelId,
                      decoration: const InputDecoration(
                        hintText: 'XXXX-XXXX-XXXX-XXXX',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: secondaryButton(),
                      onPressed: _busy ? null : _cancel,
                      child: const Text('この端末に戻す'),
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

/// Wraps the app and shows [TransferLockScreen] instead of it while this
/// device has an upload waiting.
class TransferGate extends StatelessWidget {
  const TransferGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final id = GameScope.of(context).pendingTransferId;
    if (id == null) return child;
    return Navigator(
      key: ValueKey('transfer-$id'),
      onGenerateRoute: (_) =>
          MaterialPageRoute(builder: (_) => const TransferLockScreen()),
    );
  }
}

/// ID を入力して引き継ぐ: the new device's side.
class TransferRestoreScreen extends StatefulWidget {
  const TransferRestoreScreen({super.key});

  @override
  State<TransferRestoreScreen> createState() => _TransferRestoreScreenState();
}

class _TransferRestoreScreenState extends State<TransferRestoreScreen> {
  final _id = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  void _fail(GameState game, String message) {
    game.recordTransferFailure();
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<void> _submit() async {
    final game = GameScope.of(context);
    final transfer = ServicesScope.of(context).transfer;
    if (game.transferInputLocked) {
      setState(() => _message = '入力の失敗が続いたため、1時間後にお試しください');
      return;
    }
    final id = normalizeTransferId(_id.text);
    if (id == null) {
      _fail(game, 'ID の形が正しくありません（英数字16文字）');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    TransferUpload? upload;
    try {
      upload = await transfer.fetch(id);
    } on TransferException {
      setState(() {
        _busy = false;
        _message = '通信できませんでした';
      });
      return;
    }
    if (!mounted) return;
    if (upload == null) {
      _fail(game, 'この ID は使えません');
      return;
    }
    // Read the data before anything is written, so a bad upload changes
    // nothing.
    final preview = GameState();
    try {
      preview.restore(upload.data);
    } on Object {
      setState(() {
        _busy = false;
        _message = 'このデータは読み込めません。アプリを最新版に更新してください';
      });
      return;
    }
    final saved = upload.savedAt.toLocal();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('このデータを引き継ぎますか？'),
        content: Text(
          '最高到達 ${floorLabel(preview.bestFloor)}\n'
          'ゴールド ${withCommas(preview.gold)}\n'
          'メタル ${preview.chips}\n'
          '保存日時 ${saved.year}/${saved.month}/${saved.day} '
          '${saved.hour.toString().padLeft(2, '0')}:'
          '${saved.minute.toString().padLeft(2, '0')}\n\n'
          'この端末の今のデータは上書きされます。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('引き継ぐ'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      setState(() => _busy = false);
      return;
    }
    try {
      // Each ID works once: delete the upload, then write it here.
      await transfer.delete(id);
    } on TransferException {
      setState(() {
        _busy = false;
        _message = '通信できませんでした';
      });
      return;
    }
    game.restoreFromTransfer(upload.data);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('引き継ぎが完了しました')));
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenHeader(
              leading: IconButton(
                tooltip: '戻る',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: 'ID を入力して引き継ぐ',
              help: const [
                Tip(
                  'restoreIdField',
                  'IDを入力',
                  '前の端末で発行されたIDを入力し、移行元のデータを確認してから引き継いでください。',
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    '前の端末の引き継ぎ画面に表示された ID を入力してください。'
                    'ハイフンは省略できます。',
                    style: TextStyle(fontSize: Fs.body),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('restoreIdField'),
                    controller: _id,
                    decoration: const InputDecoration(
                      hintText: 'XXXX-XXXX-XXXX-XXXX',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: primaryButton(),
                    onPressed: _busy ? null : _submit,
                    child: const Text('確認'),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message!,
                      style: TextStyle(fontSize: Fs.body, color: p.danger),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
