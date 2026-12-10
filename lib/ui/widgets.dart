import 'package:flutter/material.dart';

const ink = Color(0xFF222222);
const muted = Color(0xFF888888);
const track = Color(0xFFE5E5E5);

/// Labeled progress bar, matching the wireframe "Meter" component.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
  });

  final String label;
  final String valueText;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            Text(valueText, style: const TextStyle(fontSize: 11, color: muted)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value.clamp(0, 1),
            minHeight: 8,
            backgroundColor: track,
            color: ink,
          ),
        ),
      ],
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 12});
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        border: Border.all(color: ink, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: child,
    );
  }
}

ButtonStyle primaryButton() => FilledButton.styleFrom(
  backgroundColor: ink,
  foregroundColor: Colors.white,
  minimumSize: const Size.fromHeight(48),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
);

ButtonStyle secondaryButton() => OutlinedButton.styleFrom(
  foregroundColor: ink,
  minimumSize: const Size.fromHeight(48),
  side: const BorderSide(color: ink, width: 1.5),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
);

/// Screen title row with the gold counter, matching the wireframe header.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.trailing,
    this.leading,
    this.action,
  });

  final String title;
  final String? trailing;
  final Widget? leading;

  /// Widget after [trailing], e.g. a settings button.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: ink, width: 1.5)),
      ),
      child: Row(
        children: [
          ?leading,
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: const TextStyle(fontSize: 12)),
          ?action,
        ],
      ),
    );
  }
}

String goldText(int gold) => 'G ${withCommas(gold)}';

/// Chip count, e.g. "チップ 5".
String chipText(int chips) => 'チップ ${withCommas(chips)}';

/// [n] with thousands separators, e.g. "18,000".
String withCommas(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// Small bordered tag, e.g. "ATK" or "SR".
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.inverted = false});
  final String text;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: inverted ? Colors.white : ink),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: inverted ? Colors.white : ink,
        ),
      ),
    );
  }
}

/// Simple text chip for a category filter.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Text(e.value, style: const TextStyle(fontSize: 12)),
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            selectedColor: ink,
            backgroundColor: Colors.white,
            side: const BorderSide(color: ink),
            labelStyle: TextStyle(
              color: e.key == selected ? Colors.white : ink,
            ),
            selected: e.key == selected,
            onSelected: (_) => onSelected(e.key),
          ),
      ],
    );
  }
}
