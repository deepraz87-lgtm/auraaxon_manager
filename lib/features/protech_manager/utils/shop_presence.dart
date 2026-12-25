import 'package:cloud_firestore/cloud_firestore.dart';

/// Returns `true` only when [isOnline] is `true` and [lastSeenAt] was recorded
/// less than 5 minutes ago relative to [now] (or `DateTime.now()`).
bool isShopOnline(bool? isOnline, DateTime? lastSeenAt, {DateTime? now}) {
  if (isOnline != true || lastSeenAt == null) return false;
  final reference = now ?? DateTime.now();
  return reference.difference(lastSeenAt).inMinutes < 5;
}

/// Parses a Firestore `Timestamp`, `DateTime`, epoch milliseconds `int`,
/// or ISO-8601 `String` into a [DateTime].
DateTime? parsePresenceDateTime(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return DateTime.tryParse(trimmed);
  }
  return null;
}

String _formatLastSeen(DateTime lastSeenAt, DateTime reference) {
  final diff = reference.difference(lastSeenAt);
  if (diff.inSeconds < 60 && !diff.isNegative) {
    return 'just now';
  }
  if (diff.inMinutes < 60 && !diff.isNegative) {
    return '${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24 && !diff.isNegative) {
    return '${diff.inHours}h ago';
  }
  final local = lastSeenAt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// Builds a human-readable presence tooltip such as `"Online (windows)"`,
/// `"Last seen 12m ago"`, or `"Offline"`.
String formatPresenceTooltip({
  required bool? isOnline,
  required DateTime? lastSeenAt,
  String? onlinePlatform,
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  if (isShopOnline(isOnline, lastSeenAt, now: reference)) {
    final platform = (onlinePlatform ?? '').trim();
    return platform.isNotEmpty ? 'Online ($platform)' : 'Online';
  }
  if (lastSeenAt != null) {
    return 'Last seen ${_formatLastSeen(lastSeenAt, reference)}';
  }
  return 'Offline';
}
