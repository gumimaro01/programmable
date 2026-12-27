import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/game_state.dart';
import 'guide.dart';
import 'home_shell.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// What a [Practice] teaches.
enum PracticeCourse {
  /// The first run: make a program with one 通常攻撃, dive with it, switch to
  /// x4 and clear B10.
  dive(MainTab.home),

  /// The first visit to チップ一覧: the list, 強化合成 and 解析.
  chips(MainTab.code);

  const PracticeCourse(this.tab);

  /// The tab it starts on.
  final MainTab tab;

  /// The practice data it runs on.
  GameState start() => switch (this) {
    dive => GameState(files: []),
    // With the starter one: a chip to level up, its material, and one to
    // analyze.
    chips => GameState()..grantBlocks([BlockType.tweak, BlockType.tweak]),
  };

  List<Tip> get lessons => switch (this) {
    dive => _diveLessons,
    chips => _chipLessons,
  };

  /// The end card's title and note.
  (String, String) get ending => switch (this) {
    dive => (
      tr('チュートリアルはこれで終了です。', "That's the end of the tutorial."),
      tr(
        'ここからは自分のデータで挑戦です。「チップ一覧」を開くと、チップの強化も練習できます。',
        'Now dive with your own data. Open "Chips" to practice leveling up chips.',
      ),
    ),
    chips => (
      tr('チップ一覧のチュートリアルはこれで終了です。', "That's the end of the Chips tutorial."),
      tr(
        '絞り込み・合成・一括解析・図鑑の使い方は、チップ一覧の右上のヘルプで確認できます。',
        'For filters, synthesis, bulk analysis and the Archive, see Help at the top right of Chips.',
      ),
    ),
  };
}

List<Tip> get _diveLessons => [
  Tip(
    'tab-program',
    tr('01  /  プログラム作成', '01  /  Make a program'),
    tr(
      '練習用データで遊び方を覚えましょう。まずは敵と戦うプログラムを作ります。下の「プログラム」をタップしてください。',
      'Learn how to play with practice data. First, make a program to fight with. Tap "Program" below.',
    ),
  ),
  Tip(
    'new-file',
    tr('ファイルを作る', 'Create a file'),
    tr('「新規プログラムファイル」をタップ。', 'Tap "New program file".'),
  ),
  Tip(
    'file-info-save',
    tr('作成', 'Create'),
    tr(
      '名前は「main」にしておきました。名前・色・アイコンは後から変更できます。「作成」をタップ。',
      'It is named "main" for now. You can change the name, color and icon later. Tap "Create".',
    ),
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
    tr('プログラム完成', 'Program ready'),
    tr(
      '通常攻撃1つだけでも戦えます。変更は自動保存されるので、左上の矢印で戻りましょう。',
      'One Basic Attack is enough to fight. Changes save automatically, so go back with the arrow at the top left.',
    ),
  ),
  Tip(
    'tab-home',
    tr('02  /  ダイブ', '02  /  Dive'),
    tr('下の「ホーム」をタップしてください。', 'Tap "Home" below.'),
  ),
  Tip(
    'home-program',
    tr('実行プログラムを選ぶ', 'Choose the program to run'),
    tr(
      'ダイブで動かすプログラムをセットします。ここをタップ。',
      'Set the program that runs in the dive. Tap here.',
    ),
  ),
  Tip(
    'run-0',
    tr('main.prg をセット', 'Set main.prg'),
    tr('いま作った main.prg をタップ。', 'Tap main.prg, the one you just made.'),
  ),
  Tip(
    'dive',
    tr('B1からダイブ', 'Dive from B1'),
    tr(
      '「ダイブ開始」をタップ。プログラムが自動で戦います。各階、時間内に敵HPをゼロにすると次の階へ進みます。',
      'Tap "Start dive". The program fights by itself. Bring the enemy HP to zero in time to move on to the next floor.',
    ),
  ),
  Tip(
    'battle-speed',
    tr('03  /  4倍速', '03  /  x4 speed'),
    tr(
      '「速度」をタップすると4倍速になります。そのままB${PracticeScope.lastFloor}の中ボスを倒すまで見守りましょう。',
      'Tap "Speed" to go x4. Then watch until the mid-boss on B${PracticeScope.lastFloor} is down.',
    ),
  ),
  Tip(
    'result-home',
    tr(
      'B${PracticeScope.lastFloor}クリア',
      'B${PracticeScope.lastFloor} cleared!',
    ),
    tr(
      '練習はここまでです。本番では時間切れになるか帰還するまで、さらに深く進めます。「ホームへ」をタップ。',
      'Practice ends here. In a real dive you keep going deeper until time runs out or you return. Tap "Home".',
    ),
  ),
];

List<Tip> get _chipLessons => [
  Tip(
    'chip-tweak-0',
    tr('01  /  チップ一覧', '01  /  Chips'),
    tr(
      '持っているチップがここに並びます。練習用に「微調整」を3枚用意しました。タップして詳細を開きましょう。',
      'All your chips are listed here. There are 3 Tweak chips for practice. Tap to open the details.',
    ),
  ),
  Tip(
    'fuse-chip',
    tr('02  /  強化合成', '02  /  Level up'),
    tr(
      '同じチップを1枚消費して強化値が+1され、効果が上がります（最大+$maxBlockLevel）。タップして強化後の能力を確認しましょう。',
      'Uses one copy of the same chip for +1 and a stronger effect (max +$maxBlockLevel). Tap to see what changes.',
    ),
  ),
  Tip(
    'fuse-ok',
    tr('強化を実行', 'Confirm'),
    tr(
      '使うカードはタップで選べます。今回は選択済みなので、強化値と能力の変化を確認して「強化する」をタップ。',
      'Tap cards to choose which to use. One is picked already: check what changes, then tap "Level up".',
    ),
  ),
  Tip(
    'chip-tweak-0',
    tr('03  /  チップ解析', '03  /  Analyze chips'),
    tr(
      '「微調整」が+1になりました。使わないチップは解析できます。残った未強化の「微調整」をタップ。',
      'Tweak is now +1. Chips you do not need can be analyzed. Tap the Tweak that is left without a level.',
    ),
  ),
  Tip(
    'analyze-chip',
    tr('解析を選ぶ', 'Choose Analyze'),
    tr(
      '解析するとチップはなくなり、同じレア度の欠片になります。強化したチップほど欠片が増えます。',
      'Analyzing turns a chip into fragments of its rarity. Leveled chips give more.',
    ),
  ),
  Tip(
    'analyze-ok',
    tr('欠片を入手', 'Get fragments'),
    tr(
      '欠片5個で、図鑑から同じレア度のチップを複製するか、1ランク上のチップを合成できます。タップで解析して終了です。',
      '5 fragments copy a chip of that rarity from the Archive, or make a chip one rank higher. Tap to analyze and finish.',
    ),
  ),
];

/// The real screens and battle engine run with disposable starter data.
class Practice extends StatefulWidget {
  const Practice({super.key, this.course = PracticeCourse.dive, this.onFinish});
  final PracticeCourse course;

  /// Called at the end instead of closing the page.
  final VoidCallback? onFinish;
  @override
  State<Practice> createState() => _PracticeState();
}

class _PracticeState extends State<Practice>
    with SingleTickerProviderStateMixin {
  late GameState demo = widget.course.start();
  int step = 0;

  /// Every lesson is done: the end card (もう一度聞く / 完了する) shows.
  bool complete = false;

  /// A fusion is playing: the guide hides until its result is closed, so the
  /// animation can be skipped with a tap.
  bool playing = false;

  /// Counts restarts, so that "もう一度聞く" starts over on fresh screens.
  int run = 0;

  /// Black that covers the practice before the next screen opens.
  late final fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  List<Tip> get lessons => widget.course.lessons;

  /// Fades to black, then leaves the practice for the home screen.
  Future<void> finish() async {
    if (fade.isAnimating || fade.isCompleted) return;
    final done = fade.forward();
    setState(() {}); // the black now takes the taps
    await done;
    if (!mounted) return;
    if (widget.onFinish != null) {
      widget.onFinish!();
    } else {
      Navigator.pop(context);
    }
  }

  /// もう一度聞く: the practice again from the first lesson.
  void restart() {
    final old = demo;
    setState(() {
      demo = widget.course.start();
      step = 0;
      complete = false;
      playing = false;
      run++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void done(String target) {
    if (target == 'fusion-closed') {
      if (playing) setState(() => playing = false);
      return;
    }
    if (complete || lessons[step].target != target) return;
    if (target == 'fuse-ok') playing = true;
    if (step == lessons.length - 1) {
      setState(() => complete = true);
    } else {
      setState(() => step++);
    }
  }

  @override
  void dispose() {
    fade.dispose();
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
              key: ValueKey(('screens', run)),
              onGenerateRoute: (_) => MaterialPageRoute(
                builder: (_) => HomeShell(initialTab: widget.course.tab),
              ),
            ),
            if (complete)
              _PracticeEnd(
                course: widget.course,
                onReplay: restart,
                onFinish: finish,
              )
            else if (!playing)
              GuideLayer(
                key: ValueKey(('guide', run)),
                root: context,
                tips: lessons,
                lesson: step,
                onEnd: finish,
              ),
            IgnorePointer(
              ignoring: fade.isDismissed,
              child: FadeTransition(
                key: const Key('practice-fade'),
                opacity: fade,
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Shown when every lesson is done: listen again, or finish.
class _PracticeEnd extends StatelessWidget {
  const _PracticeEnd({
    required this.course,
    required this.onReplay,
    required this.onFinish,
  });
  final PracticeCourse course;
  final VoidCallback onReplay;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (title, note) = course.ending;
    return Material(
      key: const Key('practice-end'),
      color: Colors.black.withValues(alpha: .7),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Panel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.check_circle_outline, color: p.accent, size: 40),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: Fs.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  note,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: Fs.body, color: p.muted),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('practice-complete'),
                  style: primaryButton(),
                  onPressed: onFinish,
                  child: Text(tr('チュートリアルを完了する', 'Finish the tutorial')),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  key: const Key('practice-replay'),
                  style: secondaryButton(),
                  onPressed: onReplay,
                  child: Text(tr('もう一度聞く', 'Go through it again')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
