import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';
import '../models/comm_channel.dart';
import '../models/comm_message.dart';

class CommHubUserIdentity {
  final String uid;
  final String displayName;
  final String role;
  final String app;

  const CommHubUserIdentity({
    required this.uid,
    required this.displayName,
    this.role = 'Admin',
    this.app = 'manager',
  });
}

class CommHubService {
  static const String channelsCollection = 'comm_channels';
  static const String messagesSubcollection = 'messages';
  static const String storageRoot = 'comm_media';

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final Uuid _uuid = const Uuid();

  CommHubService({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _channelsRef =>
      _firestore.collection(channelsCollection);

  CollectionReference<Map<String, dynamic>> _messagesRef(String channelId) =>
      _channelsRef.doc(channelId).collection(messagesSubcollection);

  /// Seeds the default cross-department channels if they do not exist yet.
  Future<void> ensureDefaultChannels() async {
    final defaults = <CommChannel>[
      const CommChannel(
        id: 'all_staff',
        name: 'All Staff Broadcast',
        description: 'Company-wide updates across Manager, AuraAgent & ProTech POS',
        type: CommChannelType.announcement,
        department: 'General',
        allowedApps: ['manager', 'aura_agent', 'protech_pos'],
        lastMessage: 'Welcome to AuraAxon Cross-App Comms Hub',
        lastSenderName: 'System',
        isPinned: true,
      ),
      const CommChannel(
        id: 'dept_management',
        name: 'Management HQ',
        description: 'Leadership, approvals, finance & operations coordination',
        type: CommChannelType.department,
        department: 'Management',
        allowedApps: ['manager'],
        isPinned: true,
      ),
      const CommChannel(
        id: 'dept_sales',
        name: 'Sales & Aura Agents',
        description: 'Field sales leads, quotations, demos & agent support',
        type: CommChannelType.department,
        department: 'Sales',
        allowedApps: ['manager', 'aura_agent'],
      ),
      const CommChannel(
        id: 'dept_setup',
        name: 'Deployments & Setup',
        description: 'Client onboarding, installations & technical handoffs',
        type: CommChannelType.department,
        department: 'Setup',
        allowedApps: ['manager', 'aura_agent'],
      ),
      const CommChannel(
        id: 'dept_repairs',
        name: 'ProTech POS & Repairs',
        description: 'Shop support, POS issues, repair tickets & hardware stock',
        type: CommChannelType.department,
        department: 'Repairs',
        allowedApps: ['manager', 'protech_pos'],
      ),
    ];

    for (final channel in defaults) {
      final docRef = _channelsRef.doc(channel.id);
      final snap = await docRef.get();
      if (!snap.exists) {
        await docRef.set(channel.toMap(), SetOptions(merge: true));
      }
    }
  }

  /// Watches all communication channels ordered by pinned status then recent activity.
  Stream<List<CommChannel>> watchChannels() {
    return _channelsRef.snapshots().map((snapshot) {
      final list = snapshot.docs.map(CommChannel.fromDoc).toList();
      list.sort((a, b) {
        if (a.isPinned != b.isPinned) {
          return a.isPinned ? -1 : 1;
        }
        final aTime = a.lastMessageAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.lastMessageAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  /// Creates a new channel (department, group, or direct).
  Future<String> createChannel({
    required String name,
    required String department,
    required CommChannelType type,
    String description = '',
    List<String> allowedApps = const ['manager', 'aura_agent', 'protech_pos'],
    List<String> memberIds = const [],
    bool isPinned = false,
  }) async {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final id = slug.isEmpty
        ? 'ch_${_uuid.v4().substring(0, 8)}'
        : '${slug}_${_uuid.v4().substring(0, 4)}';

    final channel = CommChannel(
      id: id,
      name: name.trim(),
      description: description.trim(),
      type: type,
      department: department.trim(),
      memberIds: memberIds,
      allowedApps: allowedApps,
      lastMessage: 'Channel created',
      lastMessageType: 'system',
      lastSenderName: 'Manager',
      isPinned: isPinned,
    );

    await _channelsRef.doc(id).set(channel.toMap());
    return id;
  }

  /// Streams messages for a channel, newest first.
  Stream<List<CommMessage>> watchMessages(String channelId, {int limit = 100}) {
    return _messagesRef(channelId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => CommMessage.fromDoc(channelId, doc))
              .toList(),
        );
  }

  /// Sends a text message to the selected channel.
  Future<void> sendTextMessage({
    required String channelId,
    required CommHubUserIdentity sender,
    required String text,
    String? replyToMessageId,
    String? replyToPreview,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final msgRef = _messagesRef(channelId).doc();
    final message = CommMessage(
      id: msgRef.id,
      channelId: channelId,
      senderId: sender.uid,
      senderName: sender.displayName,
      senderRole: sender.role,
      senderApp: sender.app,
      type: CommMessageType.text,
      text: trimmed,
      replyToMessageId: replyToMessageId,
      replyToPreview: replyToPreview,
      readBy: [sender.uid],
      createdAt: DateTime.now(),
    );

    final batch = _firestore.batch();
    batch.set(msgRef, message.toMap());
    batch.set(
      _channelsRef.doc(channelId),
      {
        'lastMessage': trimmed,
        'lastMessageType': CommMessageType.text.name,
        'lastSenderName': sender.displayName,
        'lastMessageAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  /// Uploads image, file, or voice bytes to Firebase Storage and sends a message.
  Future<void> uploadAndSendMedia({
    required String channelId,
    required CommHubUserIdentity sender,
    required CommMessageType type,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String caption = '',
    int? durationSeconds,
    void Function(double progress)? onProgress,
  }) async {
    final msgRef = _messagesRef(channelId).doc();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$storageRoot/$channelId/${msgRef.id}/$safeName';
    final storageRef = _storage.ref().child(storagePath);

    final uploadTask = storageRef.putData(
      bytes,
      SettableMetadata(contentType: mimeType),
    );

    if (onProgress != null) {
      uploadTask.snapshotEvents.listen((event) {
        if (event.totalBytes > 0) {
          onProgress(event.bytesTransferred / event.totalBytes);
        }
      });
    }

    final snapshot = await uploadTask;
    final downloadUrl = await snapshot.ref.getDownloadURL();

    final previewLabel = caption.trim().isNotEmpty
        ? caption.trim()
        : switch (type) {
            CommMessageType.image => 'Photo: $fileName',
            CommMessageType.voice => 'Voice note (${durationSeconds ?? 0}s)',
            CommMessageType.file => 'File: $fileName',
            _ => fileName,
          };

    final message = CommMessage(
      id: msgRef.id,
      channelId: channelId,
      senderId: sender.uid,
      senderName: sender.displayName,
      senderRole: sender.role,
      senderApp: sender.app,
      type: type,
      text: caption.trim(),
      mediaUrl: downloadUrl,
      fileName: fileName,
      fileSize: bytes.length,
      mimeType: mimeType,
      durationSeconds: durationSeconds,
      readBy: [sender.uid],
      createdAt: DateTime.now(),
    );

    final batch = _firestore.batch();
    batch.set(msgRef, message.toMap());
    batch.set(
      _channelsRef.doc(channelId),
      {
        'lastMessage': previewLabel,
        'lastMessageType': type.name,
        'lastSenderName': sender.displayName,
        'lastMessageAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  /// Marks channel unread counter as 0 for the given user.
  Future<void> markChannelRead(String channelId, String userId) async {
    await _channelsRef.doc(channelId).set(
      {
        'unreadCounts': {userId: 0},
      },
      SetOptions(merge: true),
    );
  }

  /// Deletes a message from a channel.
  Future<void> deleteMessage(String channelId, String messageId) async {
    await _messagesRef(channelId).doc(messageId).delete();
  }
}
