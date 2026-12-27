import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../game/catalog.dart';
import '../game/game_state.dart';
import 'guide.dart';
import 'home_shell.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// The real screens and battle engine run with disposable starter data.
class Practice extends StatefulWidget {
  const Practice({super.key, this.onFinish, this.keepPrize = false});
  final VoidCallback? onFinish;

  /// Whether the chip from the tutorial's rare gacha pull goes to the real
  /// save (the first-run tutorial). A replay from 設定 keeps nothing.
  final bool keepPrize;
  @override
  State<Practice> createState() => _PracticeState();
}

class _PracticeState extends State<Practice>
    with SingleTickerProviderStateMixin {
  GameState demo = GameState();
  int step = 0;

  /// Every lesson is done: the end card (もう一度聞く / 完了する) shows.
  bool complete = false;

  /// The rare gacha's pull or a fusion is playing: the guide hides until
  /// the reveal is over (the fusion result is closed), so the animation can
  /// be skipped with a tap.
  bool playing = false;

  /// The chips of the first rare gacha pull, kept over restarts.
  List<BlockType>? prize;

  /// Counts restarts, so that "もう一度聞く" starts over on fresh screens.
  int run = 0;

  /// Black that covers the practice before the home screen opens.
  late final fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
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
      'tab-shop',
      tr('04  /  レアガチャ', '04  /  Rare Gacha'),
      tr(
        '新しいチップを手に入れましょう。下の「ショップ」をタップしてください。',
        'Get a new chip. Tap "Shop" below.',
      ),
    ),
    Tip(
      'shop-rare',
      tr('レアガチャを開く', 'Open the Rare Gacha'),
      tr(
        'レアガチャはR以上のチップだけが出ます。タップして開きましょう。',
        'The Rare Gacha only gives chips of R or better. Tap to open it.',
      ),
    ),
    Tip(
      'pull-chip-1',
      tr('メタルで回す', 'Pull with metal'),
      tr(
        'メタルを1個用意しました。「1回 メタル1」をタップして回しましょう。',
        'Here is 1 metal. Tap "1 pull  Metal 1" to pull.',
      ),
    ),
    Tip(
      'hacking-close',
      tr('チップ入手', 'Chip get'),
      tr(
        '入手したチップはチップ一覧に入り、プログラムに組み込めます。「閉じる」をタップ。',
        'New chips go to Chips and can be added to programs. Tap "Close".',
      ),
    ),
    Tip(
      'mining-back',
      tr('ショップへ戻る', 'Back to the shop'),
      tr('左上の矢印でショップへ戻りましょう。', 'Use the arrow at the top left to go back.'),
    ),
    Tip(
      'tab-code',
      tr('05  /  チップ強化', '05  /  Level up chips'),
      tr(
        '同じチップが重なったら強化できます。下の「チップ一覧」をタップ。',
        'Duplicate chips can level each other up. Tap "Chips" below.',
      ),
    ),
    Tip(
      'chip-tweak-0',
      tr('強化するチップを選ぶ', 'Pick a chip to level up'),
      tr(
        '練習用に「微調整」を3枚用意しました。タップして詳細を開きましょう。',
        'Here are 3 Tweak chips for practice. Tap to open the details.',
      ),
    ),
    Tip(
      'fuse-chip',
      tr('強化合成', 'Level up'),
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
      tr('06  /  チップ解析', '06  /  Analyze chips'),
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
        '欠片5個で、図鑑から同じレア度のチップを複製するか、1ランク上のチップを合成できます。タップで解析してチュートリアル終了です。',
        '5 fragments copy a chip of that rarity from the Archive, or make a chip one rank higher. Tap to analyze and finish the tutorial.',
      ),
    ),
  ];
  @override
  void initState() {
    super.initState();
    _prepare(demo);
  }

  static void _prepare(GameState demo) {
    demo.removeBlockAt(demo.files.first, 0);
    demo.selectProgram(null);
    // One metal for the rare gacha lesson.
    demo.chips = 1;
    // With the starter one: a chip to level up, its material, and one to
    // analyze.
    demo.grantBlocks([BlockType.tweak, BlockType.tweak]);
  }

  /// Fades to black, then leaves the practice for the home screen.
  Future<void> finish() async {
    if (fade.isAnimating || fade.isCompleted) return;
    final done = fade.forward();
    setState(() {}); // the black now takes the taps
    await done;
    if (!mounted) return;
    final got = prize;
    if (widget.keepPrize && got != null) {
      GameScope.of(context).grantBlocks(got);
    }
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
      demo = GameState();
      _prepare(demo);
      step = 0;
      complete = false;
      playing = false;
      run++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void done(String target) {
    if (target == 'hacking-revealed' || target == 'fusion-closed') {
      if (playing) setState(() => playing = false);
      return;
    }
    if (complete || lessons[step].target != target) return;
    if (target == 'pull-chip-1' || target == 'fuse-ok') playing = true;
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
      pulled: (got) => prize ??= got,
      child: GameScope(
        state: demo,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Navigator(
              key: ValueKey(('screens', run)),
              onGenerateRoute: (_) =>
                  MaterialPageRoute(builder: (_) => const HomeShell()),
            ),
            if (complete)
              _PracticeEnd(
                onReplay: restart,
                onFinish: finish,
                prize: widget.keepPrize ? prize : null,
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
    required this.onReplay,
    required this.onFinish,
    this.prize,
  });
  final VoidCallback onReplay;
  final VoidCallback onFinish;

  /// The chips from the rare gacha that the real save gets on finishing.
  final List<BlockType>? prize;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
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
                  tr('チュートリアルはこれで終了です。', "That's the end of the tutorial."),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: Fs.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (prize case final got?) ...[
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      'レアガチャで入手した ${got.map((t) => '[${rarityOf(t).label}] ${t.label}').join('、')} は完了後もそのまま使えます。',
                      'The ${got.map((t) => '[${rarityOf(t).label}] ${t.label}').join(', ')} from the Rare Gacha is yours to keep.',
                    ),
                    key: const Key('practice-prize'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: Fs.body, color: p.muted),
                  ),
                ],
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
