import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('auraLiveAudio.init')
external void _jsInitAudio(JSNumber sampleRate);

@JS('auraLiveAudio.enqueueBase64Pcm')
external void _jsEnqueueBase64Pcm(JSString base64Pcm, JSNumber sampleRate);

@JS('auraLiveAudio.stop')
external void _jsStopAudio();

@JS('auraLiveAudio.dispose')
external void _jsDisposeAudio();

class PcmAudioPlayer {
  final void Function()? onPlaybackStarted;
  final void Function()? onPlaybackIdle;

  PcmAudioPlayer({this.onPlaybackStarted, this.onPlaybackIdle});

  void init({int sampleRate = 24000}) {
    try {
      _jsInitAudio(sampleRate.toJS);
    } catch (_) {}
  }

  Future<void> enqueuePcm(Uint8List pcmBytes, {int sampleRate = 24000}) async {
    if (pcmBytes.isEmpty) return;
    onPlaybackStarted?.call();
    try {
      final b64 = base64Encode(pcmBytes);
      _jsEnqueueBase64Pcm(b64.toJS, sampleRate.toJS);
    } catch (_) {}
  }

  Future<void> flush({int sampleRate = 24000}) async {
    // Web Audio API schedules each chunk immediately; nothing extra to flush.
  }

  Future<void> stop() async {
    try {
      _jsStopAudio();
    } catch (_) {}
    onPlaybackIdle?.call();
  }

  void dispose() {
    try {
      _jsDisposeAudio();
    } catch (_) {}
  }
}
