
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

class TtsPlayer {
  final AudioPlayer _player = AudioPlayer();
  Future<void> playBytes(Uint8List bytes) async {
    await _player.stop();
    await _player.play(BytesSource(bytes));
  }
  Future<void> stop() async { await _player.stop(); }
  void onComplete(void Function() cb) { _player.onPlayerComplete.listen((_) => cb()); }
  Future<void> dispose() async { await _player.dispose(); }
}
