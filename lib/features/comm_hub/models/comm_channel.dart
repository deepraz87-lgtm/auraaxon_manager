import 'package:cloud_firestore/cloud_firestore.dart';

enum CommChannelType {
  department,
  group,
  direct,
  announcement;

  static CommChannelType fromString(String? value) {
    switch (value) {
      case 'group':
        return CommChannelType.group;
      case 'direct':
        return CommChannelType.direct;
      case 'announcement':
        return CommChannelType.announcement;
      case 'department':
      default:
        return CommChannelType.department;
    }
  }
}

class CommChannel {
  final String id;
  final String name;
  final String description;
  final CommChannelType type;
  final String department;
  final List<String> memberIds;
  final List<String> allowedApps;
  final String lastMessage;
  final String lastMessageType;
  final String lastSenderName;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;
  final bool isPinned;
  final Map<String, int> unreadCounts;

  const CommChannel({
    required this.id,
    required this.name,
    this.description = '',
    this.type = CommChannelType.department,
    this.department = 'General',
    this.memberIds = const [],
    this.allowedApps = const ['manager', 'aura_agent', 'protech_pos'],
    this.lastMessage = '',
    this.lastMessageType = 'text',
    this.lastSenderName = '',
    this.lastMessageAt,
    this.createdAt,
    this.isPinned = false,
    this.unreadCounts = const {},
  });

  factory CommChannel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawUnread = data['unreadCounts'];
    final Map<String, int> parsedUnread = {};
    if (rawUnread is Map) {
      rawUnread.forEach((key, value) {
        if (value is num) {
          parsedUnread[key.toString()] = value.toInt();
        }
      });
    }

    return CommChannel(
      id: doc.id,
      name: (data['name'] ?? 'Unnamed Channel').toString(),
      description: (data['description'] ?? '').toString(),
      type: CommChannelType.fromString(data['type']?.toString()),
      department: (data['department'] ?? 'General').toString(),
      memberIds: (data['memberIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      allowedApps: (data['allowedApps'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['manager', 'aura_agent', 'protech_pos'],
      lastMessage: (data['lastMessage'] ?? '').toString(),
      lastMessageType: (data['lastMessageType'] ?? 'text').toString(),
      lastSenderName: (data['lastSenderName'] ?? '').toString(),
      lastMessageAt: _parseTimestamp(data['lastMessageAt']),
      createdAt: _parseTimestamp(data['createdAt']),
      isPinned: data['isPinned'] == true,
      unreadCounts: parsedUnread,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'type': type.name,
      'department': department,
      'memberIds': memberIds,
      'allowedApps': allowedApps,
      'lastMessage': lastMessage,
      'lastMessageType': lastMessageType,
      'lastSenderName': lastSenderName,
      'lastMessageAt': lastMessageAt != null
          ? Timestamp.fromDate(lastMessageAt!)
          : FieldValue.serverTimestamp(),
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'isPinned': isPinned,
      'unreadCounts': unreadCounts,
    };
  }

  int unreadFor(String userId) => unreadCounts[userId] ?? 0;

  static DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
