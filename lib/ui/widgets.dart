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
