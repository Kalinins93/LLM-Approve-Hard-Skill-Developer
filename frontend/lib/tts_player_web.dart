
import 'dart:html' as html;
import 'dart:typed_data';

class TtsPlayer {
  html.AudioElement? _audio;
  void Function()? _onComplete;
  Future<void> playBytes(Uint8List bytes) async {
    await stop();
    final blob = html.Blob([bytes], 'audio/wav');
    final url = html.Url.createObjectUrlFromBlob(blob);
    _audio = html.AudioElement(url);
    _audio!.onEnded.listen((_) { _onComplete?.call(); });
    await _audio!.play();
  }
  Future<void> stop() async {
    _audio?.pause();
    _audio = null;
  }
  void onComplete(void Function() cb) { _onComplete = cb; }
  Future<void> dispose() async { await stop(); }
}
