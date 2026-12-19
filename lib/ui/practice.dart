import 'package:flutter/material.dart';

import '../game/game_state.dart';
import 'guide.dart';
import 'home_shell.dart';
import '../l10n/l10n.dart';

/// The real screens and battle engine run with disposable starter data.
class Practice extends StatefulWidget {
  const Practice({super.key, this.onFinish});
  final VoidCallback? onFinish;
  @override
  State<Practice> createState() => _PracticeState();
}

class _PracticeState extends State<Practice> {
  final demo = GameState();
  int step = 0;
  static final lessons = [
    Tip(
      'tab-customize',
      tr('01  /  デバイスを準備', '01  /  Prepare the device'),
      tr(
        '練習用データで遊び方を覚えましょう。下の「カスタマイズ」をタップしてください。',
        'Learn how to play with practice data. Tap "Customize" below.',
      ),
    ),
    Tip(
      'program-slot-0',
      tr('実行ファイルをセット', 'Set the file to run'),
      tr(
        'CPUは処理速度、RAMの合計は容量、SSDはチップ枠を決めます。基板下のプログラム枠をタップ。',
        'The CPU sets the speed, total RAM the capacity, and the SSD the chip slots. Tap the program slot below the board.',
      ),
    ),
    Tip(
      'practice-file',
      tr('ファイルを選択', 'Select a file'),
      tr(
        'デバイスにセットできるのは1本です。右の main.prg を選びましょう。',
        'The device runs one file. Pick main.prg on the right.',
      ),
    ),
    Tip(
      'tab-program',
      tr('02  /  プログラム編集', '02  /  Edit the program'),
      tr(
        '下の「プログラム」をタップして、処理の順番を組み立てましょう。',
        'Tap "Program" below to build the order of processing.',
      ),
    ),
    Tip(
      'first-file',
      tr('ファイルを開く', 'Open the file'),
      tr('main.prg をタップしてメニューを開きます。', 'Tap main.prg to open its menu.'),
    ),
    Tip(
      'menu-edit-code',
      tr('コード編集', 'Edit code'),
      tr('「コード編集」を選んで中身を確認しましょう。', 'Choose "Edit code" to see what\'s inside.'),
    ),
    Tip(
      'owned-normalAttack-0',
      tr('チップを選ぶ', 'Pick a chip'),
      tr(
        '下の「通常攻撃」をタップ。チップを直接ドラッグしてセットすることもできます。',
        'Tap "Basic Attack" below. You can also drag a chip straight into place.',
      ),
    ),
    Tip(
      'block-detail-action',
      tr('チップを挿す', 'Insert the chip'),
      tr(
        '「末尾に追加」を押します。上から順に処理され、最後まで進むと先頭に戻ります。',
        'Press "Add to end". Chips run from the top and loop back after the last one.',
      ),
    ),
    Tip(
      'editor-back',
      tr('保存完了', 'Saved'),
      tr(
        '変更は自動保存されます。左上の矢印で一覧へ戻りましょう。',
        'Changes save automatically. Use the arrow at the top left to go back to the list.',
      ),
    ),
    Tip(
      'tab-home',
      tr('03  /  ダイブ', '03  /  Dive'),
      tr(
        '「ホーム」をタップ。いま編集したプログラムを実行します。',
        'Tap "Home" to run the program you just edited.',
      ),
    ),
    Tip(
      'dive',
      tr('B1にダイブ', 'Dive to B1'),
      tr(
        '「ダイブ開始」をタップ。練習では1体倒すと終了します。時間内に敵HPをゼロにしましょう。',
        'Tap "Start dive". Practice ends after one enemy. Bring its HP to zero in time.',
      ),
    ),
    Tip(
      'result-home',
      tr('撃破成功', 'Enemy down'),
      tr(
        '通常のダイブでは連続して次の階へ進みます。今回は「ホームへ」をタップしましょう。',
        'In a normal dive you keep going to the next floor. This time, tap "Home".',
      ),
    ),
    Tip(
      'tab-code',
      tr('04  /  チップ一覧', '04  /  Chips'),
      tr(
        '「チップ一覧」を開いて、手持ちのチップを確認しましょう。',
        'Open "Chips" to check the chips you have.',
      ),
    ),
    Tip(
      'chip-normalAttack-0',
      tr('チップの詳細', 'Chip details'),
      tr(
        '「通常攻撃」をタップ。左上が種類、右上がレア度です。',
        'Tap "Basic Attack". Top left is the type, top right the rarity.',
      ),
    ),
    Tip(
      'training-detail',
      tr('練習完了', 'Practice complete'),
      tr(
        '重複チップは強化や解析に使えます。欠片5個で上位ランクに合成できます。右上の×で練習を終えましょう。',
        'Duplicate chips can be used to level up or analyze. 5 fragments synthesize a higher rank. Tap × at the top right to finish.',
      ),
    ),
  ];
  @override
  void initState() {
    super.initState();
    demo.removeBlockAt(demo.files.first, 0);
    demo.selectProgram(null);
  }

  void finish() {
    if (widget.onFinish != null) {
      widget.onFinish!();
    } else {
      Navigator.pop(context);
    }
  }

  void done(String target) {
    if (lessons[step].target != target) return;
    if (step == lessons.length - 1) {
      finish();
    } else {
      setState(() => step++);
    }
  }

  @override
  void dispose() {
    demo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: PracticeScope(
      complete: done,
      child: GameScope(
        state: demo,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Navigator(
              onGenerateRoute: (_) =>
                  MaterialPageRoute(builder: (_) => const HomeShell()),
            ),
            GuideLayer(
              root: context,
              tips: lessons,
              lesson: step,
              onEnd: finish,
            ),
          ],
        ),
      ),
    ),
  );
}
