import 'package:flutter/material.dart';

import '../battle/blocks.dart';
import '../l10n/l10n.dart';

class Tip {
  const Tip(this.target, this.title, this.body, {this.figure});
  final String target, title, body;

  /// Shown under the text, e.g. what icons mean.
  final Widget? figure;
}

/// Only successful actions in the training navigator advance the lesson.
class PracticeScope extends InheritedWidget {
  const PracticeScope({
    super.key,
    required this.complete,
    this.pulled,
    required super.child,
  });
  final ValueChanged<String> complete;

  /// Gets the chips of a gacha pull made in the practice.
  final ValueChanged<List<BlockType>>? pulled;
  static void reportPull(BuildContext context, List<BlockType> got) =>
      context.getInheritedWidgetOfExactType<PracticeScope>()?.pulled?.call(got);
  static bool active(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PracticeScope>() != null;
  static void done(BuildContext context, String name) =>
      context.getInheritedWidgetOfExactType<PracticeScope>()?.complete(name);
  @override
  bool updateShouldNotify(PracticeScope old) => false;
}

class HelpButton extends StatelessWidget {
  const HelpButton(this.tips, {super.key});
  final List<Tip> tips;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('ヘルプ', 'Help'),
    visualDensity: VisualDensity.compact,
    icon: const Icon(Icons.help_outline, size: 23),
    onPressed: () {
      FocusManager.instance.primaryFocus?.unfocus();
      final root = Scaffold.of(context).context;
      showGeneralDialog<void>(
        context: context,
        barrierColor: Colors.transparent,
        barrierDismissible: true,
        barrierLabel: tr('閉じる', 'Close'),
        transitionDuration: Duration.zero,
        pageBuilder: (ctx, _, _) =>
            GuideLayer(root: root, tips: tips, onEnd: () => Navigator.pop(ctx)),
      );
    },
  );
}

/// Locate the actual control after scrolling and route transitions, so a
/// highlight follows the layout even with a different font or phone size.
class GuideLayer extends StatefulWidget {
  const GuideLayer({
    super.key,
    required this.root,
    required this.tips,
    required this.onEnd,
    this.lesson,
  });
  final BuildContext root;
  final List<Tip> tips;
  final VoidCallback onEnd;
  final int? lesson;
  @override
  State<GuideLayer> createState() => _GuideLayerState();
}

class _GuideLayerState extends State<GuideLayer> {
  int page = 0;
  Rect? focus;
  int get index => widget.lesson ?? page;
  bool get practice => widget.lesson != null;
  Tip get tip => widget.tips[index];
  int generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.sizeOf(context);
    _locate();
  }

  @override
  void didUpdateWidget(GuideLayer old) {
    super.didUpdateWidget(old);
    if (old.lesson != widget.lesson) _locate();
  }

  void _locate() {
    focus = null;
    final id = ++generation;
    void measure(Duration _) {
      if (!mounted || !widget.root.mounted || generation != id) return;
      Element? target;
      void visit(Element element) {
        if (target != null || element.widget is GuideLayer) return;
        if (element.widget.key == Key(tip.target)) {
          target = element;
        } else {
          element.visitChildElements(visit);
        }
      }

      widget.root.visitChildElements(visit);
      final node = target;
      if (node == null) {
        if (practice) {
          WidgetsBinding.instance.addPostFrameCallback(measure);
        } else {
          setState(() => focus = Rect.zero);
        }
        return;
      }
      final route = ModalRoute.of(node);
      if (practice && route?.animation?.status == AnimationStatus.forward) {
        WidgetsBinding.instance.addPostFrameCallback(measure);
        return;
      }
      Scrollable.ensureVisible(node, alignment: .5);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != id) return;
        if (!node.mounted) {
          _locate();
          return;
        }
        final box = node.findRenderObject() as RenderBox;
        final layer = context.findRenderObject() as RenderBox;
        final offset = layer.globalToLocal(box.localToGlobal(Offset.zero));
        setState(
          () => focus = (offset & box.size)
              .inflate(2)
              .intersect(Offset.zero & layer.size),
        );
      });
      WidgetsBinding.instance.scheduleFrame();
    }

    WidgetsBinding.instance.addPostFrameCallback(measure);
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final rect = focus;
    final safe = MediaQuery.paddingOf(context);
    const mint = Color(0xff65ffdc);
    final last = index == widget.tips.length - 1;
    return LayoutBuilder(
      builder: (context, box) {
        final above = rect != null && rect.center.dy > box.maxHeight / 2;
        final room = rect == null
            ? 0.0
            : above
            ? rect.top - safe.top
            : box.maxHeight - rect.bottom - safe.bottom;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (rect == null)
              const AbsorbPointer(child: ColoredBox(color: Colors.transparent))
            else ...[
              ClipPath(
                clipper: _Cutout(rect),
                child: GestureDetector(
                  key: const Key('guide-backdrop'),
                  behavior: HitTestBehavior.opaque,
                  onTap: practice ? () {} : widget.onEnd,
                  // The first-run tutorial keeps the whole screen visible:
                  // only the frame and the message show. Help pages dim.
                  child: ColoredBox(
                    color: practice
                        ? Colors.transparent
                        : const Color(0xb0050914),
                  ),
                ),
              ),
              if (!practice)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onEnd,
                ),
              if (!rect.isEmpty)
                Positioned.fromRect(
                  rect: rect,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      key: const Key('guide-focus'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: mint, width: 2),
                        boxShadow: const [
                          BoxShadow(color: Color(0x3355ffe0), blurRadius: 9),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 14,
                right: 14,
                top: above
                    ? null
                    : rect.bottom + 10 + (rect.isEmpty ? safe.top : 0),
                bottom: above ? box.maxHeight - rect.top + 10 : null,
                child: Material(
                  color: const Color(0xff112235),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: Color(0xff39766f)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: (room - 18).clamp(
                        65.0,
                        tip.figure == null ? 260.0 : 340.0,
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Icon(
                                practice
                                    ? Icons.touch_app_outlined
                                    : Icons.help_outline,
                                size: 20,
                                color: mint,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  tip.title,
                                  style: const TextStyle(
                                    color: mint,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              Text(
                                '${index + 1} / ${widget.tips.length}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tip.body,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                          if (tip.figure case final figure?) ...[
                            const SizedBox(height: 6),
                            figure,
                          ],
                          if (!practice)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tr('枠の外をタップで閉じる', 'Tap outside to close'),
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: last
                                      ? widget.onEnd
                                      : () => setState(() {
                                          page++;
                                          _locate();
                                        }),
                                  child: Text(
                                    last
                                        ? tr('閉じる', 'Close')
                                        : tr('次へ', 'Next'),
                                    style: const TextStyle(color: mint),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (practice)
              Positioned(
                top: safe.top + 3,
                right: 8,
                child: Material(
                  color: const Color(0xdd091426),
                  borderRadius: BorderRadius.circular(20),
                  child: TextButton(
                    onPressed: widget.onEnd,
                    child: Text(
                      tr('練習を終了', 'End practice'),
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Cutout extends CustomClipper<Path> {
  const _Cutout(this.rect);
  final Rect rect;
  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(9)));
  @override
  bool shouldReclip(_Cutout old) => rect != old.rect;
}
