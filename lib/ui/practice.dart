import 'package:flutter/material.dart';

import '../game/game_state.dart';
import 'guide.dart';
import 'home_shell.dart';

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
  static const lessons = [
    Tip(
      'tab-customize',
      '01  /  デバイスを準備',
      '練習用データで遊び方を覚えましょう。下の「カスタマイズ」をタップしてください。',
    ),
    Tip(
      'program-slot-0',
      '実行ファイルをセット',
      'CPUは処理速度、RAMの合計は容量、SSDはチップ枠を決めます。基板下のプログラム枠をタップ。',
    ),
    Tip('practice-file', 'ファイルを選択', 'デバイスにセットできるのは1本です。右の main.prg を選びましょう。'),
    Tip('tab-program', '02  /  プログラム編集', '下の「プログラム」をタップして、処理の順番を組み立てましょう。'),
    Tip('first-file', 'ファイルを開く', 'main.prg をタップしてメニューを開きます。'),
    Tip('menu-edit-code', 'コード編集', '「コード編集」を選んで中身を確認しましょう。'),
    Tip(
      'owned-normalAttack-0',
      'チップを選ぶ',
      '下の「通常攻撃」をタップ。チップを直接ドラッグしてセットすることもできます。',
    ),
    Tip(
      'block-detail-action',
      'チップを挿す',
      '「末尾に追加」を押します。上から順に処理され、最後まで進むと先頭に戻ります。',
    ),
    Tip('editor-back', '保存完了', '変更は自動保存されます。左上の矢印で一覧へ戻りましょう。'),
    Tip('tab-home', '03  /  ダイブ', '「ホーム」をタップ。いま編集したプログラムを実行します。'),
    Tip('dive', '1Fにダイブ', '「ダイブ開始」をタップ。練習では1体倒すと終了します。時間内に敵HPをゼロにしましょう。'),
    Tip('result-home', '撃破成功', '通常のダイブでは連続して次の階へ進みます。今回は「ホームへ」をタップしましょう。'),
    Tip('tab-code', '04  /  チップ一覧', '「チップ一覧」を開いて、手持ちのチップを確認しましょう。'),
    Tip('chip-normalAttack-0', 'チップの詳細', '「通常攻撃」をタップ。左上が種類、右上がレア度です。'),
    Tip(
      'training-detail',
      '練習完了',
      '重複チップは強化や解析に使えます。欠片5個で上位ランクに合成できます。右上の×で練習を終えましょう。',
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
