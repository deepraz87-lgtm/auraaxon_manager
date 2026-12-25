enum VoiceConnectionState {
  disconnected,
  connecting,
  connected,
  listening,
  speaking,
  error,
}

class LiveLinkItem {
  final String title;
  final String url;

  const LiveLinkItem({required this.title, required this.url});
}

class LiveTranscriptEntry {
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final List<LiveLinkItem> links;

  const LiveTranscriptEntry({
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.links = const [],
  });
}

class LiveVoiceState {
  final VoiceConnectionState connectionState;
  final String statusMessage;
  final String activeTranscript;
  final List<LiveTranscriptEntry> conversationHistory;
  final List<LiveLinkItem> sharedLinks;
  final double inputVolume;
  final bool isMuted;
  final String? errorMessage;

  const LiveVoiceState({
    this.connectionState = VoiceConnectionState.disconnected,
    this.statusMessage = 'Tap Call to speak with Aura Director',
    this.activeTranscript = '',
    this.conversationHistory = const [],
    this.sharedLinks = const [],
    this.inputVolume = 0.0,
    this.isMuted = false,
    this.errorMessage,
  });

  LiveVoiceState copyWith({
    VoiceConnectionState? connectionState,
    String? statusMessage,
    String? activeTranscript,
    List<LiveTranscriptEntry>? conversationHistory,
    List<LiveLinkItem>? sharedLinks,
    double? inputVolume,
    bool? isMuted,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LiveVoiceState(
      connectionState: connectionState ?? this.connectionState,
      statusMessage: statusMessage ?? this.statusMessage,
      activeTranscript: activeTranscript ?? this.activeTranscript,
      conversationHistory: conversationHistory ?? this.conversationHistory,
      sharedLinks: sharedLinks ?? this.sharedLinks,
      inputVolume: inputVolume ?? this.inputVolume,
      isMuted: isMuted ?? this.isMuted,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
