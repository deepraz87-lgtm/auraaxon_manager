import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/gemini_live_voice_service.dart';
import 'live_voice_state.dart';

final liveVoiceServiceProvider = Provider<GeminiLiveVoiceService>((ref) {
  final service = GeminiLiveVoiceService();
  ref.onDispose(() => service.dispose());
  return service;
});

final liveVoiceNotifierProvider =
    StateNotifierProvider<LiveVoiceNotifier, LiveVoiceState>((ref) {
  final service = ref.watch(liveVoiceServiceProvider);
  return LiveVoiceNotifier(service);
});

class LiveVoiceNotifier extends StateNotifier<LiveVoiceState> {
  final GeminiLiveVoiceService _service;

  static final RegExp _urlRegex = RegExp(
    r'https?://[^\s\)\]\}\>,;"]+',
    caseSensitive: false,
  );

  LiveVoiceNotifier(this._service) : super(const LiveVoiceState()) {
    _service.onStateChanged = (status) {
      VoiceConnectionState connState = state.connectionState;
      if (status.contains('Connecting')) {
        connState = VoiceConnectionState.connecting;
      } else if (status.contains('Speaking')) {
        connState = VoiceConnectionState.speaking;
      } else if (status.contains('Connected') ||
          status.contains('Listening') ||
          status.contains('Muted')) {
        connState = VoiceConnectionState.listening;
      } else if (status.contains('Disconnected')) {
        connState = VoiceConnectionState.disconnected;
      }

      state = state.copyWith(
        statusMessage: status,
        connectionState: connState,
        clearError: connState != VoiceConnectionState.error,
      );
    };

    _service.onVolumeChanged = (volume) {
      state = state.copyWith(inputVolume: volume);
    };

    _service.onLinksReceived = (rawLinks) {
      final existingUrls = state.sharedLinks.map((e) => e.url).toSet();
      final merged = List<LiveLinkItem>.from(state.sharedLinks);
      for (final item in rawLinks) {
        final url = (item['url'] ?? '').trim();
        final title = (item['title'] ?? url).trim();
        if (url.isNotEmpty && !existingUrls.contains(url)) {
          existingUrls.add(url);
          merged.add(LiveLinkItem(title: title, url: url));
        }
      }
      state = state.copyWith(sharedLinks: merged);
    };

    _service.onTranscriptReceived = (text, {required isUser, required isFinal}) {
      if (text.trim().isEmpty) return;

      final extractedLinks = _extractLinks(text);
      List<LiveLinkItem> updatedShared = state.sharedLinks;
      if (extractedLinks.isNotEmpty) {
        final existingUrls = updatedShared.map((e) => e.url).toSet();
        final merged = List<LiveLinkItem>.from(updatedShared);
        for (final l in extractedLinks) {
          if (!existingUrls.contains(l.url)) {
            existingUrls.add(l.url);
            merged.add(l);
          }
        }
        updatedShared = merged;
      }

      if (isFinal) {
        final updatedHistory =
            List<LiveTranscriptEntry>.from(state.conversationHistory)
              ..add(
                LiveTranscriptEntry(
                  isUser: isUser,
                  text: text.trim(),
                  timestamp: DateTime.now(),
                  links: extractedLinks,
                ),
              );
        state = state.copyWith(
          activeTranscript: '',
          conversationHistory: updatedHistory,
          sharedLinks: updatedShared,
        );
      } else {
        state = state.copyWith(
          activeTranscript: '${isUser ? "You" : "Aura"}: ${text.trim()}',
          sharedLinks: updatedShared,
        );
      }
    };

    _service.onError = (err) {
      state = state.copyWith(
        connectionState: VoiceConnectionState.error,
        errorMessage: err,
        statusMessage: 'Connection error',
      );
    };
  }

  List<LiveLinkItem> _extractLinks(String text) {
    final matches = _urlRegex.allMatches(text);
    final seen = <String>{};
    final result = <LiveLinkItem>[];
    for (final m in matches) {
      var url = m.group(0) ?? '';
      while (url.endsWith('.') || url.endsWith(',') || url.endsWith('!')) {
        url = url.substring(0, url.length - 1);
      }
      if (url.isNotEmpty && seen.add(url)) {
        final uri = Uri.tryParse(url);
        final label = (uri != null && uri.host.isNotEmpty) ? uri.host : url;
        result.add(LiveLinkItem(title: label, url: url));
      }
    }
    return result;
  }

  Future<void> startSession(
    String apiKey, {
    String model = GeminiLiveVoiceService.defaultModel,
    String voiceName = GeminiLiveVoiceService.defaultVoice,
  }) async {
    if (apiKey.trim().isEmpty) {
      state = state.copyWith(
        connectionState: VoiceConnectionState.error,
        errorMessage: 'Gemini API Key is missing. Tap the tune icon to add it.',
      );
      return;
    }

    state = state.copyWith(
      connectionState: VoiceConnectionState.connecting,
      clearError: true,
      activeTranscript: '',
      conversationHistory: const [],
      sharedLinks: const [],
      isMuted: false,
    );

    const systemInstruction =
        'You are Aura Director, the AI Operations Director & Chief of Staff for AuraAxon. '
        'You are speaking live in a realtime voice call with Lahiru (Founder & Owner of AuraAxon). '
        'Official AuraAxon web URLs you know:\n'
        '- AuraAxon Manager Portal: https://auraaxon-manager.web.app\n'
        '- ProTech Manager POS Web: https://protech-manager-pos.web.app\n'
        '- ProTech Customer App: https://protech-customer.web.app\n'
        '- AuraAgent Portal: https://aura-agent.web.app\n'
        'You also have Google Search enabled. Whenever Lahiru asks for a link, website, or online resource, '
        'use Google Search (or the official AuraAxon URLs above) and clearly state the exact full https:// URL '
        'so the app can show a clickable link button for him. '
        'Speak natural, friendly Sinhala mixed with English technical terms (Singlish/Sri Lankan style). '
        'Keep your spoken voice answers concise, direct, helpful, and natural.';

    await _service.connect(
      apiKey: apiKey.trim(),
      model: model,
      voiceName: voiceName,
      systemInstruction: systemInstruction,
    );
  }

  void toggleMute() {
    final nextMuted = !state.isMuted;
    _service.setMuted(nextMuted);
    state = state.copyWith(
      isMuted: nextMuted,
      inputVolume: nextMuted ? 0.0 : state.inputVolume,
    );
  }

  void sendText(String text) {
    _service.sendTextMessage(text);
  }

  Future<void> endSession() async {
    await _service.disconnect();
    state = state.copyWith(
      connectionState: VoiceConnectionState.disconnected,
      statusMessage: 'Session ended. Tap call to reconnect.',
      inputVolume: 0.0,
      isMuted: false,
      activeTranscript: '',
    );
  }
}
