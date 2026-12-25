import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/comm_channel.dart';
import '../models/comm_message.dart';
import '../services/comm_hub_service.dart';

final commHubServiceProvider = Provider<CommHubService>((ref) {
  return CommHubService();
});

final commCurrentUserProvider = Provider<CommHubUserIdentity>((ref) {
  final user = FirebaseAuth.instance.currentUser;
  if (user != null) {
    final name = (user.displayName != null && user.displayName!.trim().isNotEmpty)
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'Manager Admin');
    return CommHubUserIdentity(
      uid: user.uid,
      displayName: name,
      role: 'Admin',
      app: 'manager',
    );
  }
  return const CommHubUserIdentity(
    uid: 'manager_portal_admin',
    displayName: 'AuraAxon Manager',
    role: 'Admin',
    app: 'manager',
  );
});

final commChannelsStreamProvider = StreamProvider<List<CommChannel>>((ref) {
  final service = ref.watch(commHubServiceProvider);
  return service.watchChannels();
});

final selectedCommChannelIdProvider = StateProvider<String?>((ref) => 'all_staff');

final commDepartmentFilterProvider = StateProvider<String>((ref) => 'All');

final commMessagesStreamProvider =
    StreamProvider.family<List<CommMessage>, String>((ref, channelId) {
  final service = ref.watch(commHubServiceProvider);
  return service.watchMessages(channelId);
});
