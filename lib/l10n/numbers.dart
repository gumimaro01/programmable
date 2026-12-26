/// How numbers read, in both languages.
library;

import 'l10n.dart';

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

/// A fusion level where there is little room: "+12", and "+1234..." once it
/// has more digits than fit.
String shortLevel(int level) {
  final s = '$level';
  return s.length <= 4 ? '+$s' : '+${s.substring(0, 4)}...';
}

/// A multiplier in about three digits: "×0.45", "×5.55", "×23.8", "×1,235".
String timesNumber(num times) {
  if (times >= 100) return '×${shortNumber(times)}';
  final s = times.toStringAsFixed(times < 10 ? 2 : 1);
  return '×${s.replaceFirst(RegExp(r'\.?0+$'), '')}';
}

const _unitsJa = [(1e16, '京'), (1e12, '兆'), (1e8, '億'), (1e4, '万')];
const _unitsEn = [
  (1e18, 'Qi'),
  (1e15, 'Qa'),
  (1e12, 'T'),
  (1e9, 'B'),
  (1e6, 'M'),
];

/// [n] in a few digits, for damage and HP that grow without end: "287,484"
/// up to six digits, then "1,437万", "27.1億", "1.04兆" or "14.3M", "2.71B",
/// "1.04T". Rounded down, so it never shows more than there is.
String shortNumber(num n) {
  if (n < 1000000) return withCommas(n.round());
  final (unit, name) = (isEnglish ? _unitsEn : _unitsJa).firstWhere(
    (u) => n >= u.$1,
  );
  final v = n / unit;
  final digits = v < 10
      ? 2
      : v < 100
      ? 1
      : 0;
  final scale = switch (digits) {
    2 => 100,
    1 => 10,
    _ => 1,
  };
  final cut = (v * scale + 1e-9).floor() / scale;
  return digits == 0
      ? '${withCommas(cut.round())}$name'
      : '${cut.toStringAsFixed(digits)}$name';
}
