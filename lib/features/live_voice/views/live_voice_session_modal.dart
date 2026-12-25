import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/live_voice_provider.dart';
import '../providers/live_voice_state.dart';
import '../services/gemini_live_voice_service.dart';

class LiveVoiceSessionModal extends ConsumerStatefulWidget {
  const LiveVoiceSessionModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const LiveVoiceSessionModal(),
    );
  }

  @override
  ConsumerState<LiveVoiceSessionModal> createState() =>
      _LiveVoiceSessionModalState();
}

class _LiveVoiceSessionModalState extends ConsumerState<LiveVoiceSessionModal>
    with SingleTickerProviderStateMixin {
  static const List<String> _availableModels = [
    'models/gemini-2.5-flash-native-audio-preview-12-2025',
    'models/gemini-2.5-flash-native-audio-preview-09-2025',
    'models/gemini-live-2.5-flash-preview',
    'models/gemini-2.0-flash-exp',
  ];

  static const List<String> _availableVoices = [
    'Puck',
    'Aoede',
    'Kore',
    'Charon',
    'Fenrir',
  ];

  late AnimationController _animController;
  final TextEditingController _apiKeyController = TextEditingController();
  final TextEditingController _textPromptController = TextEditingController();
  final ScrollController _transcriptScroll = ScrollController();

  String _selectedModel = GeminiLiveVoiceService.defaultModel;
  String _selectedVoice = GeminiLiveVoiceService.defaultVoice;
  bool _showConfigPanel = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _loadConfigAndConnect();
  }

  Future<void> _loadConfigAndConnect() async {
    final prefs = await SharedPreferences.getInstance();
    String savedKey = prefs.getString('gemini_live_api_key') ?? '';
    String savedModel = prefs.getString('gemini_live_model') ??
        GeminiLiveVoiceService.defaultModel;
    String savedVoice = prefs.getString('gemini_live_voice') ??
        GeminiLiveVoiceService.defaultVoice;

    // Also sync from AuraAxon Manager Firestore so mobile/desktop share the same key
    try {
      final doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('live_voice_config')
          .get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final cloudKey = (data['apiKey'] ?? '').toString().trim();
        final cloudModel = (data['model'] ?? '').toString().trim();
        final cloudVoice = (data['voice'] ?? '').toString().trim();

        if (cloudKey.isNotEmpty) {
          savedKey = cloudKey;
          await prefs.setString('gemini_live_api_key', savedKey);
        }
        if (cloudModel.isNotEmpty) {
          savedModel = cloudModel;
          await prefs.setString('gemini_live_model', savedModel);
        }
        if (cloudVoice.isNotEmpty) {
          savedVoice = cloudVoice;
          await prefs.setString('gemini_live_voice', savedVoice);
        }
      } else if (savedKey.isNotEmpty) {
        // Backfill existing local key into cloud so other devices get it automatically
        await FirebaseFirestore.instance
            .collection('settings')
            .doc('live_voice_config')
            .set({
          'apiKey': savedKey,
          'model': savedModel,
          'voice': savedVoice,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _apiKeyController.text = savedKey;
      _selectedModel = _availableModels.contains(savedModel)
          ? savedModel
          : GeminiLiveVoiceService.defaultModel;
      _selectedVoice = _availableVoices.contains(savedVoice)
          ? savedVoice
          : GeminiLiveVoiceService.defaultVoice;
      _showConfigPanel = savedKey.isEmpty;
    });

    if (savedKey.isNotEmpty) {
      ref.read(liveVoiceNotifierProvider.notifier).startSession(
            savedKey,
            model: _selectedModel,
            voiceName: _selectedVoice,
          );
    }
  }

  Future<void> _saveConfigAndConnect() async {
    final key = _apiKeyController.text.trim();
    if (key.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_live_api_key', key);
    await prefs.setString('gemini_live_model', _selectedModel);
    await prefs.setString('gemini_live_voice', _selectedVoice);

    try {
      await FirebaseFirestore.instance
          .collection('settings')
          .doc('live_voice_config')
          .set({
        'apiKey': key,
        'model': _selectedModel,
        'voice': _selectedVoice,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}

    if (!mounted) return;
    setState(() => _showConfigPanel = false);

    ref.read(liveVoiceNotifierProvider.notifier).startSession(
          key,
          model: _selectedModel,
          voiceName: _selectedVoice,
        );
  }

  void _sendTypedMessage() {
    final text = _textPromptController.text.trim();
    if (text.isEmpty) return;
    ref.read(liveVoiceNotifierProvider.notifier).sendText(text);
    _textPromptController.clear();
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _copyLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Link copied to clipboard.'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Widget _buildLinkChip(LiveLinkItem link) {
    return Container(
      margin: const EdgeInsets.only(top: 6, right: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF00BFA6).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF00BFA6).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _openLink(link.url),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 14,
                    color: Color(0xFF64FFDA),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 210),
                    child: Text(
                      link.title.isNotEmpty ? link.title : link.url,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF64FFDA),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: () => _copyLink(link.url),
            child: const Padding(
              padding: EdgeInsets.only(right: 8, left: 2, top: 6, bottom: 6),
              child: Icon(Icons.copy_rounded, size: 13, color: Colors.white60),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _apiKeyController.dispose();
    _textPromptController.dispose();
    _transcriptScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voiceState = ref.watch(liveVoiceNotifierProvider);
    final isConnected =
        voiceState.connectionState == VoiceConnectionState.listening ||
            voiceState.connectionState == VoiceConnectionState.speaking;
    final isConnecting =
        voiceState.connectionState == VoiceConnectionState.connecting;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_transcriptScroll.hasClients) {
        _transcriptScroll.animateTo(
          _transcriptScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: const BoxDecoration(
          color: Color(0xFF1E1E2C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 20,
              spreadRadius: 5,
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Column(
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 48,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/images/auraaxon_icon.png',
                          width: 36,
                          height: 36,
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Aura Director Live',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Voice: $_selectedVoice • Realtime AI Call',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            _showConfigPanel
                                ? Icons.close
                                : Icons.tune_rounded,
                            color: Colors.white70,
                          ),
                          tooltip: 'Configure Gemini API Key & Voice',
                          onPressed: () {
                            setState(() => _showConfigPanel = !_showConfigPanel);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white54),
                          tooltip: 'Close',
                          onPressed: () {
                            ref
                                .read(liveVoiceNotifierProvider.notifier)
                                .endSession();
                            Navigator.pop(context);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(color: Colors.white12, height: 20),

                // Config Panel
                if (_showConfigPanel) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF252538),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Gemini API Key (Live Audio)',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _apiKeyController,
                          obscureText: true,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'AIzaSy...',
                            hintStyle: const TextStyle(color: Colors.white30),
                            filled: true,
                            fillColor: const Color(0xFF1E1E2C),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: _selectedModel,
                                dropdownColor: const Color(0xFF252538),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Live Model',
                                  isDense: true,
                                ),
                                items: _availableModels
                                    .map(
                                      (m) => DropdownMenuItem(
                                        value: m,
                                        child: Text(
                                          m.replaceFirst('models/', ''),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedModel = val);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _selectedVoice,
                                dropdownColor: const Color(0xFF252538),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Voice',
                                  isDense: true,
                                ),
                                items: _availableVoices
                                    .map(
                                      (v) => DropdownMenuItem(
                                        value: v,
                                        child: Text(v),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedVoice = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton.icon(
                            onPressed: _saveConfigAndConnect,
                            icon: const Icon(Icons.call, size: 16),
                            label: const Text('Save & Connect'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF6C63FF),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Orb Visualizer + Status
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    children: [
                      AnimatedBuilder(
                        animation: _animController,
                        builder: (context, child) {
                          final waveScale = isConnected
                              ? 1.0 +
                                  (voiceState.inputVolume * 0.45) +
                                  (_animController.value * 0.1)
                              : 1.0;
                          final isSpeaking = voiceState.connectionState ==
                              VoiceConnectionState.speaking;

                          return Container(
                            width: 108 * waveScale,
                            height: 108 * waveScale,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: isSpeaking
                                    ? [
                                        Colors.cyanAccent
                                            .withValues(alpha: 0.85),
                                        const Color(0xFF6C63FF)
                                            .withValues(alpha: 0.35),
                                        Colors.transparent,
                                      ]
                                    : voiceState.isMuted
                                        ? [
                                            Colors.orangeAccent
                                                .withValues(alpha: 0.7),
                                            const Color(0xFF252538)
                                                .withValues(alpha: 0.4),
                                            Colors.transparent,
                                          ]
                                        : [
                                            const Color(0xFF6C63FF),
                                            const Color(0xFF252538)
                                                .withValues(alpha: 0.4),
                                            Colors.transparent,
                                          ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (isSpeaking
                                          ? Colors.cyanAccent
                                          : const Color(0xFF6C63FF))
                                      .withValues(alpha: 0.35),
                                  blurRadius: 24 * waveScale,
                                  spreadRadius: 6 * waveScale,
                                ),
                              ],
                            ),
                            child: Center(
                              child: isConnecting
                                  ? const CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    )
                                  : Icon(
                                      isSpeaking
                                          ? Icons.volume_up_rounded
                                          : voiceState.isMuted
                                              ? Icons.mic_off_rounded
                                              : isConnected
                                                  ? Icons.mic_rounded
                                                  : Icons.headset_mic_rounded,
                                      size: 40,
                                      color: Colors.white,
                                    ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        voiceState.statusMessage,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: voiceState.connectionState ==
                                  VoiceConnectionState.speaking
                              ? Colors.cyanAccent
                              : isConnected
                                  ? Colors.greenAccent
                                  : Colors.white70,
                        ),
                      ),
                      if (voiceState.errorMessage != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          voiceState.errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Live Transcript History
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF252538),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: voiceState.conversationHistory.isEmpty &&
                            voiceState.activeTranscript.isEmpty
                        ? const Center(
                            child: Text(
                              'Live Sinhala / English conversation transcript will appear here...',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white38,
                                fontSize: 13,
                              ),
                            ),
                          )
                        : ListView(
                            controller: _transcriptScroll,
                            children: [
                              ...voiceState.conversationHistory.map(
                                (entry) => Align(
                                  alignment: entry.isUser
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    constraints:
                                        const BoxConstraints(maxWidth: 420),
                                    decoration: BoxDecoration(
                                      color: entry.isUser
                                          ? const Color(0xFF6C63FF)
                                              .withValues(alpha: 0.25)
                                          : Colors.white
                                              .withValues(alpha: 0.07),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${entry.isUser ? "You" : "Aura"}: ${entry.text}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13,
                                          ),
                                        ),
                                        if (entry.links.isNotEmpty)
                                          Wrap(
                                            children: entry.links
                                                .map(_buildLinkChip)
                                                .toList(),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (voiceState.activeTranscript.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(top: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.cyanAccent
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    voiceState.activeTranscript,
                                    style: const TextStyle(
                                      color: Colors.cyanAccent,
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),

                // Live Shared Links Strip (from Google Search grounding or AI replies)
                if (voiceState.sharedLinks.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF252538),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF00BFA6).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Links from Aura Director:',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Wrap(
                          children: voiceState.sharedLinks
                              .map(_buildLinkChip)
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // Optional quick text input during active call
                if (isConnected) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textPromptController,
                          onSubmitted: (_) => _sendTypedMessage(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Type a quick note to Aura Director...',
                            hintStyle: const TextStyle(
                              color: Colors.white38,
                              fontSize: 12.5,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: const Color(0xFF252538),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _sendTypedMessage,
                        icon: const Icon(
                          Icons.send_rounded,
                          color: Color(0xFF6C63FF),
                        ),
                        tooltip: 'Send Text',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                // Call Controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isConnected) ...[
                      FloatingActionButton(
                        heroTag: 'muteToggle',
                        mini: true,
                        backgroundColor: voiceState.isMuted
                            ? Colors.orangeAccent
                            : const Color(0xFF252538),
                        foregroundColor: Colors.white,
                        onPressed: () => ref
                            .read(liveVoiceNotifierProvider.notifier)
                            .toggleMute(),
                        child: Icon(
                          voiceState.isMuted ? Icons.mic_off : Icons.mic,
                        ),
                      ),
                      const SizedBox(width: 24),
                    ],
                    FloatingActionButton(
                      heroTag: 'callToggle',
                      backgroundColor: isConnected
                          ? Colors.redAccent
                          : const Color(0xFF6C63FF),
                      foregroundColor: Colors.white,
                      onPressed: isConnecting
                          ? null
                          : () {
                              if (isConnected) {
                                ref
                                    .read(liveVoiceNotifierProvider.notifier)
                                    .endSession();
                              } else {
                                if (_apiKeyController.text.trim().isEmpty) {
                                  setState(() => _showConfigPanel = true);
                                } else {
                                  ref
                                      .read(liveVoiceNotifierProvider.notifier)
                                      .startSession(
                                        _apiKeyController.text,
                                        model: _selectedModel,
                                        voiceName: _selectedVoice,
                                      );
                                }
                              }
                            },
                      child: Icon(
                        isConnected ? Icons.call_end : Icons.call,
                        size: 28,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
