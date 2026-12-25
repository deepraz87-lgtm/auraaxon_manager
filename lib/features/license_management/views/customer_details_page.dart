import 'package:flutter/material.dart';
import '../../protech_manager/services/pos_firebase_service.dart';
import '../../protech_manager/utils/shop_presence.dart';
import '../../protech_manager/widgets/shop_presence_dot.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/license_model.dart';

// Provider to fetch the specific customer document in real-time from POS Firebase
final customerProfileProvider =
    StreamProvider.family<Map<String, dynamic>?, String>((ref, id) async* {
      final firestore = await PosFirebaseService.getFirestore();
      yield* firestore
          .collection('business_profiles')
          .doc(id)
          .snapshots()
          .map((doc) => doc.data());
    });

class CustomerDetailsPage extends ConsumerWidget {
  final LicenseModel license;

  const CustomerDetailsPage({super.key, required this.license});

  Future<void> _editBusinessType(
    BuildContext context,
    String id,
    String currentType,
  ) async {
    final firestore = await PosFirebaseService.getFirestore();
    final Map<String, List<String>> tabsByType = {};
    final List<String> businessTypes = [];

    try {
      final typesSnap = await firestore.collection('business_types').get();
      for (final doc in typesSnap.docs) {
        final data = doc.data();
        final name = (data['name']?.toString().trim().isNotEmpty == true)
            ? data['name'].toString().trim()
            : doc.id;
        if (!businessTypes.contains(name)) {
          businessTypes.add(name);
        }
        if (data['allowedTabs'] is List) {
          tabsByType[name] = (data['allowedTabs'] as List)
              .map((e) => e.toString())
              .toList();
        }
      }
    } catch (_) {}

    if (businessTypes.isEmpty) {
      businessTypes.addAll(const [
        'Mobile Phone Shop',
        'Restaurant / Cafe',
        'Grocery / Supermarket',
        'Pharmacy',
        'Electronics',
        'Clothing / Apparel',
        'Hardware / Construction',
        'Service Center',
        'Other',
      ]);
    }

    if (currentType.isNotEmpty &&
        currentType != 'Not Set' &&
        !businessTypes.contains(currentType)) {
      businessTypes.insert(0, currentType);
    }

    String selectedType = businessTypes.contains(currentType)
        ? currentType
        : businessTypes.first;

    if (!context.mounted) return;

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        String tempType = selectedType;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF252538),
              title: const Text(
                'Edit Business Type',
                style: TextStyle(color: Colors.white),
              ),
              content: DropdownButtonFormField<String>(
                value: tempType,
                dropdownColor: const Color(0xFF1E1E2C),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white54),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.blueAccent),
                  ),
                ),
                items: businessTypes.map((type) {
                  return DropdownMenuItem(value: type, child: Text(type));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => tempType = val);
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, tempType),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null && result != currentType) {
      try {
        final updateData = <String, dynamic>{
          'businessType': result,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        final matchedTabs = tabsByType[result];
        if (matchedTabs != null && matchedTabs.isNotEmpty) {
          updateData['allowedTabs'] = matchedTabs;
        }
        await firestore
            .collection('business_profiles')
            .doc(id)
            .set(updateData, SetOptions(merge: true));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Business Type updated successfully.'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customerAsync = ref.watch(customerProfileProvider(license.id));

    return Scaffold(
      backgroundColor: const Color(0xFF1E1E2C),
      appBar: AppBar(
        title: Text('${license.customerName} Details'),
        backgroundColor: const Color(0xFF252538),
        elevation: 0,
      ),
      body: customerAsync.when(
        data: (data) {
          if (data == null) {
            return const Center(
              child: Text(
                'Customer data not found.',
                style: TextStyle(color: Colors.white),
              ),
            );
          }

          // Convert data map to a list of entries for easy display
          final mutableData = Map<String, dynamic>.from(data);
          if (!mutableData.containsKey('businessType')) {
            mutableData['businessType'] = 'Not Set';
          }

          final entries = mutableData.entries.toList();
          entries.sort((a, b) => a.key.compareTo(b.key));

          final isOnline = data['isOnline'] == true;
          final lastSeenAt = parsePresenceDateTime(data['lastSeenAt']);
          final rawPlatform = (data['onlinePlatform'] ?? '').toString().trim();
          final onlinePlatform = rawPlatform.isNotEmpty ? rawPlatform : null;
          final rawVersion = (data['appVersion'] ?? '').toString().trim();
          final appVersionLabel = rawVersion.isNotEmpty
              ? (rawVersion.startsWith('v') ? rawVersion : 'v$rawVersion')
              : null;
          final presenceLabel = formatPresenceTooltip(
            isOnline: isOnline,
            lastSeenAt: lastSeenAt,
            onlinePlatform: onlinePlatform,
          );

          return Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ShopPresenceDot(
                          isOnline: isOnline,
                          lastSeenAt: lastSeenAt,
                          onlinePlatform: onlinePlatform,
                          size: 12,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          license.customerName,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        if (appVersionLabel != null) ...[
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blueAccent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.blueAccent.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              appVersionLabel,
                              style: const TextStyle(
                                color: Color(0xFF93C5FD),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 12),
                        Text(
                          presenceLabel,
                          style: TextStyle(
                            fontSize: 13,
                            color: isShopOnline(isOnline, lastSeenAt)
                                ? const Color(0xFF4ADE80)
                                : Colors.white54,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: license.isActive
                            ? Colors.green.withValues(alpha: 0.1)
                            : Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: license.isActive
                              ? Colors.green
                              : Colors.redAccent,
                        ),
                      ),
                      child: Text(
                        license.isActive
                            ? 'Active License'
                            : 'Suspended License',
                        style: TextStyle(
                          color: license.isActive
                              ? Colors.green
                              : Colors.redAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(24.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF252538),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (context, index) =>
                          const Divider(color: Colors.white12),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 1,
                                child: Text(
                                  entry.key,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.value.toString(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    if (entry.key == 'businessType')
                                      IconButton(
                                        icon: const Icon(
                                          Icons.edit,
                                          color: Colors.blueAccent,
                                          size: 20,
                                        ),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _editBusinessType(
                                          context,
                                          license.id,
                                          entry.value.toString(),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Text(
            'Error: $error',
            style: const TextStyle(color: Colors.red),
          ),
        ),
      ),
    );
  }
}
