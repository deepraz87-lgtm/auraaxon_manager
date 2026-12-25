import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../models/comm_channel.dart';
import '../models/comm_message.dart';
import '../providers/comm_hub_providers.dart';
import '../widgets/comm_message_bubble.dart';
import '../widgets/create_channel_dialog.dart';

class CommHubPage extends ConsumerStatefulWidget {
  const CommHubPage({super.key});

  @override
  ConsumerState<CommHubPage> createState() => _CommHubPageState();
}

class _CommHubPageState extends ConsumerState<CommHubPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _composerCtrl = TextEditingController();
  final FocusNode _composerFocus = FocusNode();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _voiceRecorder = AudioRecorder();

  String _searchQuery = '';
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String _uploadLabel = '';
  CommMessage? _replyingTo;
  bool _mobileShowingChat = false;

  // Voice recording state
  bool _isRecordingVoice = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  static const _departments = [
    'All',
    'General',
    'Management',
    'Sales',
    'Setup',
    'Repairs',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(commHubServiceProvider).ensureDefaultChannels().catchError((e) {
        debugPrint('Comms Hub seed warning: $e');
      });
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _voiceRecorder.dispose();
    _searchCtrl.dispose();
    _composerCtrl.dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  String _guessMimeType(String fileName, {CommMessageType? fallbackType}) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.doc')) return 'application/msword';
    if (lower.endsWith('.docx')) {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
    if (lower.endsWith('.xlsx')) {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (lower.endsWith('.csv')) return 'text/csv';
    if (lower.endsWith('.zip')) return 'application/zip';
    if (lower.endsWith('.m4a')) return 'audio/mp4';
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.ogg')) return 'audio/ogg';
    if (fallbackType == CommMessageType.image) return 'image/jpeg';
    if (fallbackType == CommMessageType.voice) return 'audio/mp4';
    return 'application/octet-stream';
  }

  Future<void> _sendText(String channelId) async {
    final text = _composerCtrl.text.trim();
    if (text.isEmpty) return;

    final sender = ref.read(commCurrentUserProvider);
    final service = ref.read(commHubServiceProvider);
    final reply = _replyingTo;

    _composerCtrl.clear();
    setState(() => _replyingTo = null);

    try {
      await service.sendTextMessage(
        channelId: channelId,
        sender: sender,
        text: text,
        replyToMessageId: reply?.id,
        replyToPreview: reply == null
            ? null
            : '${reply.senderName}: ${reply.text.isNotEmpty ? reply.text : (reply.fileName ?? reply.type.name)}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e')),
        );
      }
    }
  }

  Future<void> _pickAndSendImage(String channelId) async {
    if (_isUploading) return;
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _uploadBytes(
        channelId: channelId,
        type: CommMessageType.image,
        bytes: bytes,
        fileName: picked.name,
        mimeType: _guessMimeType(picked.name, fallbackType: CommMessageType.image),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image upload failed: $e')),
        );
      }
    }
  }

  Future<void> _pickAndSendFile(String channelId) async {
    if (_isUploading) return;
    try {
      final file = await FilePicker.pickFile();
      if (file == null) return;
      final bytes = await file.readAsBytes();

      final ext = (file.extension ?? '').toLowerCase();
      final isImage = ['png', 'jpg', 'jpeg', 'webp', 'gif'].contains(ext);
      final type = isImage ? CommMessageType.image : CommMessageType.file;

      await _uploadBytes(
        channelId: channelId,
        type: type,
        bytes: bytes,
        fileName: file.name,
        mimeType: _guessMimeType(file.name, fallbackType: type),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File upload failed: $e')),
        );
      }
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_isUploading || _isRecordingVoice) return;
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voice note recording is supported on Desktop & Mobile apps.'),
        ),
      );
      return;
    }

    try {
      final hasPerm = await _voiceRecorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Microphone permission is required.')),
          );
        }
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _voiceRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 96000,
          sampleRate: 44100,
        ),
        path: filePath,
      );

      _recordTimer?.cancel();
      setState(() {
        _isRecordingVoice = true;
        _recordSeconds = 0;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _recordSeconds += 1);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start voice recording: $e')),
        );
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTimer?.cancel();
    try {
      await _voiceRecorder.cancel();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _recordSeconds = 0;
      });
    }
  }

  Future<void> _stopAndSendVoiceRecording(String channelId) async {
    _recordTimer?.cancel();
    final duration = _recordSeconds;
    setState(() {
      _isRecordingVoice = false;
      _recordSeconds = 0;
    });

    try {
      final path = await _voiceRecorder.stop();
      if (path == null || path.isEmpty) return;
      final bytes = await XFile(path).readAsBytes();
      final fileName = 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _uploadBytes(
        channelId: channelId,
        type: CommMessageType.voice,
        bytes: bytes,
        fileName: fileName,
        mimeType: 'audio/mp4',
        durationSeconds: duration > 0 ? duration : 1,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Voice note upload failed: $e')),
        );
      }
    }
  }

  Future<void> _uploadBytes({
    required String channelId,
    required CommMessageType type,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    int? durationSeconds,
  }) async {
    final sender = ref.read(commCurrentUserProvider);
    final service = ref.read(commHubServiceProvider);
    final caption = _composerCtrl.text.trim();

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.05;
      _uploadLabel = 'Uploading $fileName...';
    });

    try {
      await service.uploadAndSendMedia(
        channelId: channelId,
        sender: sender,
        type: type,
        bytes: bytes,
        fileName: fileName,
        mimeType: mimeType,
        caption: caption,
        durationSeconds: durationSeconds,
        onProgress: (p) {
          if (mounted) {
            setState(() => _uploadProgress = p.clamp(0.05, 1.0));
          }
        },
      );
      if (caption.isNotEmpty) {
        _composerCtrl.clear();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0.0;
          _uploadLabel = '';
        });
      }
    }
  }

  Future<void> _openCreateChannelDialog() async {
    final result = await CreateChannelDialog.show(context);
    if (result == null) return;
    try {
      final newId = await ref.read(commHubServiceProvider).createChannel(
            name: result.name,
            description: result.description,
            department: result.department,
            type: result.type,
            allowedApps: result.allowedApps,
            isPinned: result.isPinned,
          );
      ref.read(selectedCommChannelIdProvider.notifier).state = newId;
      if (mounted) {
        setState(() => _mobileShowingChat = true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create channel: $e')),
        );
      }
    }
  }

  IconData _channelIcon(CommChannelType type) {
    switch (type) {
      case CommChannelType.announcement:
        return Icons.campaign_outlined;
      case CommChannelType.direct:
        return Icons.person_outline;
      case CommChannelType.group:
        return Icons.group_outlined;
      case CommChannelType.department:
        return Icons.tag;
    }
  }

  String _formatShortTime(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    if (now.year == dt.year && now.month == dt.month && now.day == dt.day) {
      final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final min = dt.minute.toString().padLeft(2, '0');
      return '$hour:$min ${dt.hour >= 12 ? 'PM' : 'AM'}';
    }
    return '${dt.day}/${dt.month}';
  }

  @override
  Widget build(BuildContext context) {
    final channelsAsync = ref.watch(commChannelsStreamProvider);
    final selectedId = ref.watch(selectedCommChannelIdProvider);
    final deptFilter = ref.watch(commDepartmentFilterProvider);
    final currentUser = ref.watch(commCurrentUserProvider);
    final isWide = MediaQuery.of(context).size.width >= 900;

    return channelsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              Text(
                'Unable to load Comms Hub: $err',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
      data: (allChannels) {
        final filteredChannels = allChannels.where((ch) {
          final matchesDept = deptFilter == 'All' ||
              ch.department.toLowerCase() == deptFilter.toLowerCase();
          final q = _searchQuery.trim().toLowerCase();
          final matchesQuery = q.isEmpty ||
              ch.name.toLowerCase().contains(q) ||
              ch.department.toLowerCase().contains(q) ||
              ch.lastMessage.toLowerCase().contains(q);
          return matchesDept && matchesQuery;
        }).toList();

        CommChannel? activeChannel;
        if (allChannels.isNotEmpty) {
          activeChannel = allChannels.firstWhere(
            (c) => c.id == selectedId,
            orElse: () => allChannels.first,
          );
        }

        if (isWide) {
          return Row(
            children: [
              SizedBox(
                width: 320,
                child: _buildChannelSidebar(
                  filteredChannels,
                  activeChannel?.id,
                  deptFilter,
                  currentUser.uid,
                ),
              ),
              const VerticalDivider(width: 1, thickness: 1, color: Colors.white12),
              Expanded(
                child: activeChannel == null
                    ? _buildEmptyState()
                    : _buildChatPane(activeChannel, currentUser.uid, isMobile: false),
              ),
            ],
          );
        }

        // Mobile / compact layout
        if (_mobileShowingChat && activeChannel != null) {
          return _buildChatPane(activeChannel, currentUser.uid, isMobile: true);
        }
        return _buildChannelSidebar(
          filteredChannels,
          activeChannel?.id,
          deptFilter,
          currentUser.uid,
        );
      },
    );
  }

  Widget _buildChannelSidebar(
    List<CommChannel> channels,
    String? activeId,
    String deptFilter,
    String currentUid,
  ) {
    return Container(
      color: const Color(0xFF212131),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
            child: Row(
              children: [
                const Icon(Icons.forum_rounded, color: Color(0xFF6C63FF), size: 22),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Comms Hub',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Manager · AuraAgent · ProTech',
                        style: TextStyle(fontSize: 11, color: Colors.white54),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'New Channel',
                  onPressed: _openCreateChannelDialog,
                  icon: const Icon(Icons.add_circle_outline, color: Color(0xFF6C63FF)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search channels or messages...',
                prefixIcon: const Icon(Icons.search, size: 18, color: Colors.white54),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: const Color(0xFF1A1A27),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: _departments.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final dept = _departments[index];
                final selected = deptFilter == dept;
                return ChoiceChip(
                  label: Text(dept, style: const TextStyle(fontSize: 11.5)),
                  selected: selected,
                  selectedColor: const Color(0xFF6C63FF),
                  backgroundColor: const Color(0xFF2B2B40),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : Colors.white70,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    ref.read(commDepartmentFilterProvider.notifier).state = dept;
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: Colors.white12),
          Expanded(
            child: channels.isEmpty
                ? const Center(
                    child: Text(
                      'No channels match your filter.',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                    itemCount: channels.length,
                    itemBuilder: (context, index) {
                      final ch = channels[index];
                      final isSelected = ch.id == activeId;
                      final unread = ch.unreadFor(currentUid);

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF6C63FF).withValues(alpha: 0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: isSelected
                              ? Border.all(
                                  color: const Color(0xFF6C63FF).withValues(alpha: 0.45),
                                )
                              : null,
                        ),
                        child: ListTile(
                          dense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: isSelected
                                ? const Color(0xFF6C63FF)
                                : const Color(0xFF2E2E44),
                            child: Icon(
                              _channelIcon(ch.type),
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                          title: Row(
                            children: [
                              if (ch.isPinned) ...[
                                const Icon(
                                  Icons.push_pin,
                                  size: 12,
                                  color: Colors.amberAccent,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Expanded(
                                child: Text(
                                  ch.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Text(
                                _formatShortTime(ch.lastMessageAt),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: Colors.white38,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ch.lastMessage.isNotEmpty
                                        ? (ch.lastSenderName.isNotEmpty
                                            ? '${ch.lastSenderName}: ${ch.lastMessage}'
                                            : ch.lastMessage)
                                        : ch.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.white54,
                                    ),
                                  ),
                                ),
                                if (unread > 0)
                                  Container(
                                    margin: const EdgeInsets.only(left: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6C63FF),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$unread',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          onTap: () {
                            ref.read(selectedCommChannelIdProvider.notifier).state =
                                ch.id;
                            ref
                                .read(commHubServiceProvider)
                                .markChannelRead(ch.id, currentUid)
                                .catchError((_) {});
                            setState(() {
                              _replyingTo = null;
                              _mobileShowingChat = true;
                            });
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatPane(
    CommChannel channel,
    String currentUid, {
    required bool isMobile,
  }) {
    final messagesAsync = ref.watch(commMessagesStreamProvider(channel.id));

    return Container(
      color: const Color(0xFF1E1E2C),
      child: Column(
        children: [
          // Channel header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFF252538),
              border: Border(bottom: BorderSide(color: Colors.white12)),
            ),
            child: Row(
              children: [
                if (isMobile)
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => setState(() => _mobileShowingChat = false),
                  ),
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFF6C63FF).withValues(alpha: 0.25),
                  child: Icon(
                    _channelIcon(channel.type),
                    color: const Color(0xFF6C63FF),
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              channel.name,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              channel.department,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (channel.description.isNotEmpty)
                        Text(
                          channel.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, color: Colors.white54),
                        ),
                    ],
                  ),
                ),
                // Connected app badges
                if (!isMobile)
                  Wrap(
                    spacing: 6,
                    children: channel.allowedApps.map((app) {
                      final label = switch (app) {
                        'aura_agent' => 'AuraAgent',
                        'protech_pos' => 'ProTech',
                        _ => 'Manager',
                      };
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E2C),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Text(
                          label,
                          style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),

          // Upload progress bar
          if (_isUploading)
            Container(
              color: const Color(0xFF252538),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _uploadLabel,
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: _uploadProgress,
                          minHeight: 4,
                          backgroundColor: Colors.white12,
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(Color(0xFF6C63FF)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Messages stream
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text(
                  'Failed to load messages: $e',
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
              data: (messages) {
                if (messages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 46,
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No messages in ${channel.name} yet',
                          style: const TextStyle(color: Colors.white54, fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Send a message, photo, file, or voice note below.',
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderId == currentUid;
                    return CommMessageBubble(
                      message: msg,
                      isMe: isMe,
                      onReply: () {
                        setState(() => _replyingTo = msg);
                        _composerFocus.requestFocus();
                      },
                      onDelete: isMe
                          ? () => ref
                              .read(commHubServiceProvider)
                              .deleteMessage(channel.id, msg.id)
                          : null,
                    );
                  },
                );
              },
            ),
          ),

          // Reply preview bar
          if (_replyingTo != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF252538),
                border: Border(top: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.reply, size: 18, color: Color(0xFF6C63FF)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Replying to ${_replyingTo!.senderName}: ${_replyingTo!.text.isNotEmpty ? _replyingTo!.text : (_replyingTo!.fileName ?? _replyingTo!.type.name)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18, color: Colors.white54),
                    onPressed: () => setState(() => _replyingTo = null),
                  ),
                ],
              ),
            ),

          // Composer bar
          _buildComposer(channel.id),
        ],
      ),
    );
  }

  Widget _buildComposer(String channelId) {
    if (_isRecordingVoice) {
      final mins = (_recordSeconds ~/ 60).toString().padLeft(2, '0');
      final secs = (_recordSeconds % 60).toString().padLeft(2, '0');
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: const BoxDecoration(
          color: Color(0xFF252538),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Row(
          children: [
            const Icon(Icons.fiber_manual_record, color: Colors.redAccent, size: 16),
            const SizedBox(width: 8),
            Text(
              'Recording voice note... $mins:$secs',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _cancelVoiceRecording,
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              label: const Text('Cancel', style: TextStyle(color: Colors.redAccent)),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6C63FF),
                foregroundColor: Colors.white,
              ),
              onPressed: () => _stopAndSendVoiceRecording(channelId),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text('Send Voice'),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFF252538),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Send Image',
            onPressed: _isUploading ? null : () => _pickAndSendImage(channelId),
            icon: const Icon(Icons.image_outlined, color: Colors.white70),
          ),
          IconButton(
            tooltip: 'Attach File (PDF, Docs, Excel, ZIP)',
            onPressed: _isUploading ? null : () => _pickAndSendFile(channelId),
            icon: const Icon(Icons.attach_file_rounded, color: Colors.white70),
          ),
          IconButton(
            tooltip: 'Record Voice Note',
            onPressed: _isUploading ? null : _startVoiceRecording,
            icon: const Icon(Icons.mic_none_rounded, color: Colors.white70),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.enter &&
                    !HardwareKeyboard.instance.isShiftPressed) {
                  _sendText(channelId);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _composerCtrl,
                focusNode: _composerFocus,
                minLines: 1,
                maxLines: 4,
                style: const TextStyle(fontSize: 13.5, color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Write a message... (Enter to send, Shift+Enter for new line)',
                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                  filled: true,
                  fillColor: const Color(0xFF1A1A27),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6C63FF),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _isUploading ? null : () => _sendText(channelId),
            child: const Icon(Icons.send_rounded, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Text(
        'Select or create a channel to start communicating.',
        style: TextStyle(color: Colors.white54),
      ),
    );
  }
}
