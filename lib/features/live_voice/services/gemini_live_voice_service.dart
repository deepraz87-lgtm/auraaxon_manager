import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'pcm_audio_player.dart';

class GeminiLiveVoiceService {
  static const String defaultModel =
      'models/gemini-2.5-flash-native-audio-preview-12-2025';
  static const String defaultVoice = 'Puck';

  final AudioRecorder _audioRecorder = AudioRecorder();
  late final PcmAudioPlayer _pcmPlayer;

  WebSocketChannel? _channel;
  StreamSubscription? _audioStreamSub;
  StreamSubscription? _socketSub;
  Timer? _setupFallbackTimer;
  Timer? _speakingIdleTimer;

  void Function(String text, {required bool isUser, required bool isFinal})?
      onTranscriptReceived;
  void Function(List<Map<String, String>> links)? onLinksReceived;
  void Function(String state)? onStateChanged;
  void Function(double volume)? onVolumeChanged;
  void Function(String error)? onError;

  bool _isConnected = false;
  bool _isMuted = false;
  bool _micStarted = false;
  final StringBuffer _currentAiTranscript = StringBuffer();
  final StringBuffer _currentUserTranscript = StringBuffer();

  bool get isConnected => _isConnected;
  bool get isMuted => _isMuted;

  GeminiLiveVoiceService() {
    _pcmPlayer = PcmAudioPlayer(
      onPlaybackStarted: () {
        onStateChanged?.call('Aura Director Speaking...');
      },
      onPlaybackIdle: () {
        if (_isConnected) {
          onStateChanged?.call(
            _isMuted ? 'Muted (Connected)' : 'Listening to your voice...',
          );
        }
      },
    );
  }

  void setMuted(bool muted) {
    _isMuted = muted;
    if (_isConnected) {
      onStateChanged?.call(
        _isMuted ? 'Muted (Connected)' : 'Listening to your voice...',
      );
      if (_isMuted) {
        onVolumeChanged?.call(0.0);
      }
    }
  }

  Future<void> connect({
    required String apiKey,
    String model = defaultModel,
    String voiceName = defaultVoice,
    String? systemInstruction,
  }) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      onError?.call('Gemini API Key is missing.');
      return;
    }

    await disconnect(silent: true);

    try {
      onStateChanged?.call('Connecting to Gemini Live API...');
      _pcmPlayer.init(sampleRate: 24000);

      final normalizedModel =
          model.startsWith('models/') ? model : 'models/$model';

      final uri = Uri.parse(
        'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=${Uri.encodeQueryComponent(cleanKey)}',
      );

      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;

      final setupMessage = {
        'setup': {
          'model': normalizedModel,
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
              'voiceConfig': {
                'prebuiltVoiceConfig': {
                  'voiceName': voiceName,
                },
              },
            },
          },
          'inputAudioTranscription': {},
          'outputAudioTranscription': {},
          'tools': [
            {'googleSearch': {}},
          ],
          if (systemInstruction != null && systemInstruction.trim().isNotEmpty)
            'systemInstruction': {
              'parts': [
                {'text': systemInstruction.trim()},
              ],
            },
        },
      };

      _socketSub = _channel!.stream.listen(
        _handleServerMessage,
        onError: (err) {
          debugPrint('Gemini Live WebSocket error: $err');
          onError?.call('WebSocket error: $err');
          disconnect();
        },
        onDone: () {
          final closeCode = _channel?.closeCode;
          final closeReason = _channel?.closeReason;
          if (_isConnected && closeCode != null && closeCode != 1000) {
            onError?.call(
              'Connection closed ($closeCode)${closeReason != null && closeReason.isNotEmpty ? ': $closeReason' : ''}',
            );
          }
          disconnect();
        },
      );

      _isConnected = true;
      _micStarted = false;
      _channel!.sink.add(jsonEncode(setupMessage));

      // Fallback: if setupComplete doesn't arrive within 4s, start mic anyway
      _setupFallbackTimer?.cancel();
      _setupFallbackTimer = Timer(const Duration(seconds: 4), () {
        if (_isConnected && !_micStarted) {
          _startRecordingAndStreaming();
        }
      });
    } catch (e) {
      debugPrint('Gemini Live connection failed: $e');
      onError?.call('Connection failed: $e');
      await disconnect();
    }
  }

  Future<void> _startRecordingAndStreaming() async {
    if (_micStarted || !_isConnected) return;
    _micStarted = true;
    _setupFallbackTimer?.cancel();

    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (!hasPermission) {
        onError?.call(
          'Microphone permission denied. Allow microphone access in browser/system settings.',
        );
        return;
      }

      const recordConfig = RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        echoCancel: true,
        noiseSuppress: true,
        autoGain: true,
      );

      final stream = await _audioRecorder.startStream(recordConfig);
      onStateChanged?.call(
        _isMuted ? 'Muted (Connected)' : 'Listening to your voice...',
      );

      _audioStreamSub = stream.listen(
        (Uint8List chunk) {
          if (!_isConnected || _channel == null || _isMuted) return;
          if (chunk.isEmpty) return;

          _calculateVolume(chunk);

          final realtimeInput = {
            'realtimeInput': {
              'audio': {
                'mimeType': 'audio/pcm;rate=16000',
                'data': base64Encode(chunk),
              },
            },
          };

          try {
            _channel!.sink.add(jsonEncode(realtimeInput));
          } catch (_) {}
        },
        onError: (err) {
          debugPrint('Mic stream error: $err');
        },
      );
    } catch (e) {
      debugPrint('Failed to start mic stream: $e');
      onError?.call('Microphone error: $e');
    }
  }

  /// Allows sending a typed message mid-call to Aura Director
  void sendTextMessage(String text) {
    final clean = text.trim();
    if (!_isConnected || _channel == null || clean.isEmpty) return;

    onTranscriptReceived?.call(clean, isUser: true, isFinal: true);

    final payload = {
      'clientContent': {
        'turns': [
          {
            'role': 'user',
            'parts': [
              {'text': clean},
            ],
          },
        ],
        'turnComplete': true,
      },
    };
    _channel!.sink.add(jsonEncode(payload));
  }

  void _calculateVolume(Uint8List chunk) {
    if (chunk.isEmpty) return;
    int sum = 0;
    for (int i = 0; i < chunk.length - 1; i += 2) {
      int sample = (chunk[i + 1] << 8) | chunk[i];
      if (sample > 32767) sample -= 65536;
      sum += sample.abs();
    }
    final samples = chunk.length ~/ 2;
    if (samples == 0) return;
    final avg = sum / samples;
    final normalized = (avg / 4500.0).clamp(0.0, 1.0);
    onVolumeChanged?.call(normalized);
  }

  void _handleServerMessage(dynamic message) {
    try {
      String rawText;
      if (message is String) {
        rawText = message;
      } else if (message is Uint8List) {
        rawText = utf8.decode(message);
      } else if (message is List<int>) {
        rawText = utf8.decode(message);
      } else {
        return;
      }

      final decoded = jsonDecode(rawText);
      if (decoded is! Map<String, dynamic>) return;

      // 1. Setup acknowledgement -> begin mic streaming
      if (decoded.containsKey('setupComplete')) {
        onStateChanged?.call('Connected. Starting microphone...');
        _startRecordingAndStreaming();
        return;
      }

      final serverContent = decoded['serverContent'];
      if (serverContent is! Map<String, dynamic>) return;

      // 2. Barge-in / interruption by user
      if (serverContent['interrupted'] == true) {
        _pcmPlayer.stop();
        _currentAiTranscript.clear();
        onStateChanged?.call('Listening to your voice...');
        return;
      }

      // 3. Input (user speech) live transcription
      final inputTrans = serverContent['inputTranscription'];
      if (inputTrans is Map && inputTrans['text'] != null) {
        final chunk = inputTrans['text'].toString();
        if (chunk.isNotEmpty) {
          _currentUserTranscript.write(chunk);
          onTranscriptReceived?.call(
            _currentUserTranscript.toString().trim(),
            isUser: true,
            isFinal: false,
          );
        }
      }

      // 4. Output (AI speech) live transcription
      final outputTrans = serverContent['outputTranscription'];
      if (outputTrans is Map && outputTrans['text'] != null) {
        final chunk = outputTrans['text'].toString();
        if (chunk.isNotEmpty) {
          _currentAiTranscript.write(chunk);
          onTranscriptReceived?.call(
            _currentAiTranscript.toString().trim(),
            isUser: false,
            isFinal: false,
          );
        }
      }

      // 5. Model turn audio/text parts
      final modelTurn = serverContent['modelTurn'];
      if (modelTurn is Map && modelTurn['parts'] is List) {
        // Finalize any pending user transcript once AI starts responding
        if (_currentUserTranscript.isNotEmpty) {
          onTranscriptReceived?.call(
            _currentUserTranscript.toString().trim(),
            isUser: true,
            isFinal: true,
          );
          _currentUserTranscript.clear();
        }

        for (final part in (modelTurn['parts'] as List)) {
          if (part is! Map) continue;

          final inlineData = part['inlineData'];
          if (inlineData is Map && inlineData['data'] != null) {
            final mime = (inlineData['mimeType'] ?? '').toString();
            final rate = _parseSampleRate(mime) ?? 24000;
            final rawAudio = base64Decode(inlineData['data'].toString());
            _pcmPlayer.enqueuePcm(rawAudio, sampleRate: rate);

            _speakingIdleTimer?.cancel();
            _speakingIdleTimer = Timer(const Duration(milliseconds: 1200), () {
              if (_isConnected) {
                onStateChanged?.call(
                  _isMuted ? 'Muted (Connected)' : 'Listening to your voice...',
                );
              }
            });
          }

          final textPart = part['text'];
          if (textPart != null && textPart.toString().trim().isNotEmpty) {
            _currentAiTranscript.write(textPart.toString());
            onTranscriptReceived?.call(
              _currentAiTranscript.toString().trim(),
              isUser: false,
              isFinal: false,
            );
          }
        }
      }

      // 6. Grounding metadata links from Google Search
      final grounding = serverContent['groundingMetadata'];
      if (grounding is Map && grounding['groundingChunks'] is List) {
        final foundLinks = <Map<String, String>>[];
        for (final chunk in (grounding['groundingChunks'] as List)) {
          if (chunk is Map && chunk['web'] is Map) {
            final web = chunk['web'] as Map;
            final uri = (web['uri'] ?? '').toString().trim();
            final title = (web['title'] ?? uri).toString().trim();
            if (uri.startsWith('http://') || uri.startsWith('https://')) {
              foundLinks.add({'title': title, 'url': uri});
            }
          }
        }
        if (foundLinks.isNotEmpty) {
          onLinksReceived?.call(foundLinks);
        }
      }

      // 7. Turn complete -> flush remaining audio & finalize AI transcript
      if (serverContent['turnComplete'] == true) {
        _pcmPlayer.flush(sampleRate: 24000);
        if (_currentAiTranscript.isNotEmpty) {
          onTranscriptReceived?.call(
            _currentAiTranscript.toString().trim(),
            isUser: false,
            isFinal: true,
          );
          _currentAiTranscript.clear();
        }
      }
    } catch (e) {
      debugPrint('Error parsing Gemini Live message: $e');
    }
  }

  int? _parseSampleRate(String mimeType) {
    final match = RegExp(r'rate=(\d+)').firstMatch(mimeType);
    if (match != null) {
      return int.tryParse(match.group(1) ?? '');
    }
    return null;
  }

  Future<void> disconnect({bool silent = false}) async {
    _isConnected = false;
    _micStarted = false;
    _setupFallbackTimer?.cancel();
    _setupFallbackTimer = null;
    _speakingIdleTimer?.cancel();
    _speakingIdleTimer = null;
    _currentAiTranscript.clear();
    _currentUserTranscript.clear();

    await _audioStreamSub?.cancel();
    _audioStreamSub = null;
    await _socketSub?.cancel();
    _socketSub = null;

    try {
      await _audioRecorder.stop();
    } catch (_) {}
    try {
      await _pcmPlayer.stop();
    } catch (_) {}
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;

    if (!silent) {
      onStateChanged?.call('Disconnected');
    }
  }

  void dispose() {
    disconnect(silent: true);
    _audioRecorder.dispose();
    _pcmPlayer.dispose();
  }
}
