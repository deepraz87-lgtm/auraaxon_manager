import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/comm_message.dart';
import 'voice_note_bubble.dart';

class CommMessageBubble extends StatelessWidget {
  final CommMessage message;
  final bool isMe;
  final VoidCallback onReply;
  final VoidCallback? onDelete;

  const CommMessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.onReply,
    this.onDelete,
  });

  Color _appBadgeColor(String senderApp) {
    switch (senderApp) {
      case 'aura_agent':
        return const Color(0xFF00BFA5);
      case 'protech_pos':
        return const Color(0xFFFFA726);
      case 'manager':
      default:
        return const Color(0xFF6C63FF);
    }
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  Future<void> _openExternalUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open attachment URL.')),
      );
    }
  }

  void _showImageLightbox(BuildContext context, String url, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF151522),
        insetPadding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Open in browser / download',
                    icon: const Icon(Icons.open_in_new, color: Colors.white70),
                    onPressed: () => _openExternalUrl(context, url),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Failed to load image'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (message.type == CommMessageType.system) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            message.text,
            style: const TextStyle(fontSize: 12, color: Colors.white60),
          ),
        ),
      );
    }

    final bubbleColor =
        isMe ? const Color(0xFF6C63FF) : const Color(0xFF2B2B40);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 12),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(isMe ? 14 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 14),
            ),
            border: isMe
                ? null
                : Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header row: sender name + app badge + quick actions
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      message.senderName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isMe ? Colors.white : const Color(0xFFB3AEFF),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: isMe
                          ? Colors.black26
                          : _appBadgeColor(message.senderApp).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      message.appBadgeLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isMe
                            ? Colors.white70
                            : _appBadgeColor(message.senderApp),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.more_horiz,
                      size: 16,
                      color: Colors.white54,
                    ),
                    color: const Color(0xFF252538),
                    onSelected: (value) {
                      if (value == 'reply') {
                        onReply();
                      } else if (value == 'copy' && message.text.isNotEmpty) {
                        Clipboard.setData(ClipboardData(text: message.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Message copied'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      } else if (value == 'delete' && onDelete != null) {
                        onDelete!();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'reply', child: Text('Reply')),
                      if (message.text.isNotEmpty)
                        const PopupMenuItem(value: 'copy', child: Text('Copy text')),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete', style: TextStyle(color: Colors.redAccent)),
                        ),
                    ],
                  ),
                ],
              ),

              // Reply preview
              if (message.replyToPreview != null &&
                  message.replyToPreview!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(6),
                    border: const Border(
                      left: BorderSide(color: Colors.white70, width: 2.5),
                    ),
                  ),
                  child: Text(
                    message.replyToPreview!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                  ),
                ),
              ],

              const SizedBox(height: 6),

              // Content by type
              if (message.type == CommMessageType.image &&
                  message.mediaUrl != null) ...[
                GestureDetector(
                  onTap: () => _showImageLightbox(
                    context,
                    message.mediaUrl!,
                    message.fileName ?? 'Image',
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 260, maxWidth: 320),
                      child: Image.network(
                        message.mediaUrl!,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            width: 240,
                            height: 160,
                            color: Colors.black26,
                            alignment: Alignment.center,
                            child: const CircularProgressIndicator(strokeWidth: 2),
                          );
                        },
                        errorBuilder: (_, _, _) => Container(
                          width: 240,
                          height: 120,
                          color: Colors.black26,
                          alignment: Alignment.center,
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.broken_image_outlined, color: Colors.white54),
                              SizedBox(height: 4),
                              Text('Image unavailable', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (message.text.isNotEmpty) const SizedBox(height: 6),
              ],

              if (message.type == CommMessageType.file &&
                  message.mediaUrl != null) ...[
                InkWell(
                  onTap: () => _openExternalUrl(context, message.mediaUrl!),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.insert_drive_file_outlined,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                message.fileName ?? 'Attachment',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (message.formattedFileSize.isNotEmpty)
                                Text(
                                  '${message.formattedFileSize} · Tap to open',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white60,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.download_rounded, color: Colors.white70, size: 18),
                      ],
                    ),
                  ),
                ),
                if (message.text.isNotEmpty) const SizedBox(height: 6),
              ],

              if (message.type == CommMessageType.voice &&
                  message.mediaUrl != null) ...[
                VoiceNoteBubble(
                  url: message.mediaUrl!,
                  durationSeconds: message.durationSeconds,
                  isMe: isMe,
                ),
                if (message.text.isNotEmpty) const SizedBox(height: 6),
              ],

              if (message.text.isNotEmpty)
                SelectableText(
                  message.text,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Colors.white,
                    height: 1.35,
                  ),
                ),

              const SizedBox(height: 4),
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  _formatTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isMe ? Colors.white70 : Colors.white54,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
