import 'package:cloud_firestore/cloud_firestore.dart';

enum CommMessageType {
  text,
  image,
  file,
  voice,
  system;

  static CommMessageType fromString(String? value) {
    switch (value) {
      case 'image':
        return CommMessageType.image;
      case 'file':
        return CommMessageType.file;
      case 'voice':
        return CommMessageType.voice;
      case 'system':
        return CommMessageType.system;
      case 'text':
      default:
        return CommMessageType.text;
    }
  }
}

class CommMessage {
  final String id;
  final String channelId;
  final String senderId;
  final String senderName;
  final String senderRole;
  final String senderApp; // 'manager' | 'aura_agent' | 'protech_pos'
  final CommMessageType type;
  final String text;
  final String? mediaUrl;
  final String? fileName;
  final int? fileSize;
  final String? mimeType;
  final int? durationSeconds;
  final String? replyToMessageId;
  final String? replyToPreview;
  final String? linkedEntityType;
  final String? linkedEntityId;
  final List<String> readBy;
  final DateTime createdAt;

  const CommMessage({
    required this.id,
    required this.channelId,
    required this.senderId,
    required this.senderName,
    this.senderRole = 'Admin',
    this.senderApp = 'manager',
    this.type = CommMessageType.text,
    this.text = '',
    this.mediaUrl,
    this.fileName,
    this.fileSize,
    this.mimeType,
    this.durationSeconds,
    this.replyToMessageId,
    this.replyToPreview,
    this.linkedEntityType,
    this.linkedEntityId,
    this.readBy = const [],
    required this.createdAt,
  });

  factory CommMessage.fromDoc(
    String channelId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return CommMessage(
      id: doc.id,
      channelId: channelId,
      senderId: (data['senderId'] ?? '').toString(),
      senderName: (data['senderName'] ?? 'Unknown').toString(),
      senderRole: (data['senderRole'] ?? 'Staff').toString(),
      senderApp: (data['senderApp'] ?? 'manager').toString(),
      type: CommMessageType.fromString(data['type']?.toString()),
      text: (data['text'] ?? '').toString(),
      mediaUrl: data['mediaUrl']?.toString(),
      fileName: data['fileName']?.toString(),
      fileSize: (data['fileSize'] is num) ? (data['fileSize'] as num).toInt() : null,
      mimeType: data['mimeType']?.toString(),
      durationSeconds: (data['durationSeconds'] is num)
          ? (data['durationSeconds'] as num).toInt()
          : null,
      replyToMessageId: data['replyToMessageId']?.toString(),
      replyToPreview: data['replyToPreview']?.toString(),
      linkedEntityType: data['linkedEntityType']?.toString(),
      linkedEntityId: data['linkedEntityId']?.toString(),
      readBy: (data['readBy'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: _parseTimestamp(data['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'channelId': channelId,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'senderApp': senderApp,
      'type': type.name,
      'text': text,
      if (mediaUrl != null) 'mediaUrl': mediaUrl,
      if (fileName != null) 'fileName': fileName,
      if (fileSize != null) 'fileSize': fileSize,
      if (mimeType != null) 'mimeType': mimeType,
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
      if (replyToPreview != null) 'replyToPreview': replyToPreview,
      if (linkedEntityType != null) 'linkedEntityType': linkedEntityType,
      if (linkedEntityId != null) 'linkedEntityId': linkedEntityId,
      'readBy': readBy,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  String get formattedFileSize {
    final size = fileSize ?? 0;
    if (size <= 0) return '';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get appBadgeLabel {
    switch (senderApp) {
      case 'aura_agent':
        return 'AuraAgent';
      case 'protech_pos':
        return 'ProTech POS';
      case 'manager':
      default:
        return 'Manager';
    }
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
