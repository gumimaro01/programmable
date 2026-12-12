// Writes every sound effect and music loop as a WAV file, to listen to them
// outside the app: dart run tool/render_audio.dart [out_dir]
import 'dart:io';

import 'package:programmable/audio/sounds.dart';

void main(List<String> args) {
  final dir = Directory(args.isEmpty ? 'build/audio' : args.first)
    ..createSync(recursive: true);
  for (final s in Sfx.values) {
    File('${dir.path}/se_${s.name}.wav').writeAsBytesSync(renderSfx(s));
  }
  for (final b in Bgm.values) {
    final watch = Stopwatch()..start();
    File('${dir.path}/bgm_${b.name}.wav').writeAsBytesSync(renderBgm(b));
    stdout.writeln('bgm ${b.name}: ${watch.elapsedMilliseconds} ms');
  }
  stdout.writeln(
    'Wrote ${Sfx.values.length + Bgm.values.length} files to ${dir.path}',
  );
}
