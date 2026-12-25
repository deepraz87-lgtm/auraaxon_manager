import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

class PcmAudioPlayer {
  final AudioPlayer _player = AudioPlayer();
  final BytesBuilder _buffer = BytesBuilder(copy: false);
  final Queue<Uint8List> _queue = Queue<Uint8List>();
  bool _isPlaying = false;
  int _sampleRate = 24000;

  // ~0.4 seconds of 24kHz 16-bit mono PCM = 19,200 bytes
  static const int _minChunkBytes = 19200;

  final void Function()? onPlaybackStarted;
  final void Function()? onPlaybackIdle;

  PcmAudioPlayer({this.onPlaybackStarted, this.onPlaybackIdle});

  void init({int sampleRate = 24000}) {
    _sampleRate = sampleRate;
  }

  Future<void> enqueuePcm(Uint8List pcmBytes, {int sampleRate = 24000}) async {
    if (pcmBytes.isEmpty) return;
    _sampleRate = sampleRate;
    _buffer.add(pcmBytes);
    if (_buffer.length >= _minChunkBytes) {
      await flush(sampleRate: sampleRate);
    }
  }

  Future<void> flush({int sampleRate = 24000}) async {
    _sampleRate = sampleRate;
    if (_buffer.isEmpty) return;
    final raw = _buffer.takeBytes();
    final wav = _addWavHeader(raw, _sampleRate, 1, 16);
    _queue.add(wav);
    if (!_isPlaying) {
      _drainQueue();
    }
  }

  Future<void> _drainQueue() async {
    if (_isPlaying) return;
    _isPlaying = true;
    onPlaybackStarted?.call();

    while (_queue.isNotEmpty && _isPlaying) {
      final wavBytes = _queue.removeFirst();
      try {
        await _player.play(BytesSource(wavBytes));
        await _player.onPlayerComplete.first.timeout(
          const Duration(seconds: 15),
          onTimeout: () {},
        );
      } catch (_) {}
    }

    _isPlaying = false;
    onPlaybackIdle?.call();
  }

  Future<void> stop() async {
    _isPlaying = false;
    _buffer.clear();
    _queue.clear();
    try {
      await _player.stop();
    } catch (_) {}
    onPlaybackIdle?.call();
  }

  void dispose() {
    stop();
    _player.dispose();
  }

  Uint8List _addWavHeader(
    Uint8List pcmData,
    int sampleRate,
    int channels,
    int bitsPerSample,
  ) {
    final byteRate = sampleRate * channels * (bitsPerSample ~/ 8);
    final blockAlign = channels * (bitsPerSample ~/ 8);
    final totalDataLen = pcmData.length;
    final totalAudioLen = totalDataLen + 36;

    final header = Uint8List(44);
    final view = ByteData.view(header.buffer);

    header.setRange(0, 4, 'RIFF'.codeUnits);
    view.setUint32(4, totalAudioLen, Endian.little);
    header.setRange(8, 12, 'WAVE'.codeUnits);

    header.setRange(12, 16, 'fmt '.codeUnits);
    view.setUint32(16, 16, Endian.little);
    view.setUint16(20, 1, Endian.little);
    view.setUint16(22, channels, Endian.little);
    view.setUint32(24, sampleRate, Endian.little);
    view.setUint32(28, byteRate, Endian.little);
    view.setUint16(32, blockAlign, Endian.little);
    view.setUint16(34, bitsPerSample, Endian.little);

    header.setRange(36, 40, 'data'.codeUnits);
    view.setUint32(40, totalDataLen, Endian.little);

    final complete = BytesBuilder(copy: false);
    complete.add(header);
    complete.add(pcmData);
    return complete.toBytes();
  }
}
