import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';

import '../utils/shop_presence.dart';
import 'pos_firebase_service.dart';

export '../utils/shop_presence.dart';

/// Metadata for a ProTech Manager shop loaded from Firestore `business_profiles`.
class InspectedShopProfile {
  final String shopId;
  final String businessName;
  final String email;
  final String phone;
  final String businessType;
  final String status;
  final bool showInCustomerApp;
  final List<String> allowedTabs;
  final bool isOnline;
  final DateTime? lastSeenAt;
  final String? onlinePlatform;
  final String? appVersion;
  final DateTime? lastFullSyncAt;
  final String? lastFullSyncStatus;
  final DateTime? lastForceUploadAt;
  final String? lastForceUploadStatus;

  const InspectedShopProfile({
    required this.shopId,
    required this.businessName,
    required this.email,
    required this.phone,
    required this.businessType,
    required this.status,
    required this.showInCustomerApp,
    required this.allowedTabs,
    this.isOnline = false,
    this.lastSeenAt,
    this.onlinePlatform,
    this.appVersion,
    this.lastFullSyncAt,
    this.lastFullSyncStatus,
    this.lastForceUploadAt,
    this.lastForceUploadStatus,
  });

  bool get isCurrentlyOnline => isShopOnline(isOnline, lastSeenAt);

  /// Resolves shop status prioritizing `isActive == true` over legacy
  /// `status` strings (such as `'pending'`), unless explicitly restricted.
  static String resolveStatus(Map<String, dynamic> data) {
    final rawStatus = (data['status'] ?? '').toString().trim();
    final normalized = rawStatus.toLowerCase();
    final isRestricted = normalized == 'suspended' ||
        normalized == 'blocked' ||
        normalized == 'rejected';
    final isActive = data['isActive'] == true;

    if (isActive && !isRestricted) {
      return 'active';
    }
    if (rawStatus.isNotEmpty) {
      return rawStatus;
    }
    if (data.containsKey('isActive')) {
      return isActive ? 'active' : 'inactive';
    }
    return 'unknown';
  }

  factory InspectedShopProfile.fromMap(
    String shopId,
    Map<String, dynamic> data,
  ) {
    final rawName =
        (data['businessName'] ?? data['shopName'] ?? '').toString().trim();
    final resolvedStatus = resolveStatus(data);

    final rawTabs = data['allowedTabs'];
    final tabs = rawTabs is Iterable
        ? rawTabs.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    final rawPlatform = (data['onlinePlatform'] ?? '').toString().trim();
    final rawVersion = (data['appVersion'] ?? '').toString().trim();
    final rawSyncStatus = (data['lastFullSyncStatus'] ?? '').toString().trim();
    final rawForceUploadStatus =
        (data['lastForceUploadStatus'] ?? '').toString().trim();

    return InspectedShopProfile(
      shopId: shopId,
      businessName: rawName.isNotEmpty ? rawName : 'Unnamed Shop ($shopId)',
      email: (data['email'] ?? '').toString().trim(),
      phone: (data['phone'] ?? '').toString().trim(),
      businessType: (data['businessType'] ?? 'General').toString().trim(),
      status: resolvedStatus,
      showInCustomerApp: data['showInCustomerApp'] != false,
      allowedTabs: tabs,
      isOnline: data['isOnline'] == true,
      lastSeenAt: parsePresenceDateTime(data['lastSeenAt']),
      onlinePlatform: rawPlatform.isNotEmpty ? rawPlatform : null,
      appVersion: rawVersion.isNotEmpty ? rawVersion : null,
      lastFullSyncAt: parsePresenceDateTime(data['lastFullSyncAt']),
      lastFullSyncStatus: rawSyncStatus.isNotEmpty ? rawSyncStatus : null,
      lastForceUploadAt: parsePresenceDateTime(data['lastForceUploadAt']),
      lastForceUploadStatus:
          rawForceUploadStatus.isNotEmpty ? rawForceUploadStatus : null,
    );
  }

  factory InspectedShopProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return InspectedShopProfile.fromMap(
      doc.id,
      doc.data() ?? const <String, dynamic>{},
    );
  }
}

/// Paginated/capped read-only snapshot of a single Supabase table scoped by `shop_id`.
class SupabaseTableResult {
  final List<Map<String, dynamic>> rows;
  final int totalCount;
  final String? error;

  const SupabaseTableResult({
    required this.rows,
    required this.totalCount,
    this.error,
  });

  int get deletedCount => rows.where(ShopInspectorService.isRowDeleted).length;
}

/// Complete read-only cloud snapshot for a single ProTech Manager shop.
class ShopCloudSnapshot {
  final String shopId;
  final DateTime fetchedAt;
  final SupabaseTableResult sales;
  final SupabaseTableResult repairs;
  final SupabaseTableResult customers;
  final SupabaseTableResult products;
  final SupabaseTableResult settings;

  const ShopCloudSnapshot({
    required this.shopId,
    required this.fetchedAt,
    required this.sales,
    required this.repairs,
    required this.customers,
    required this.products,
    required this.settings,
  });
}

/// Strictly read-only service for inspecting ProTech Manager shop profiles
/// in Firestore (`pos-system-1-49ec7`) and live data in Supabase scoped by `shop_id`.
class ShopInspectorService {
  static const String _supabaseRestBase =
      'https://phjjotipbdovmmhdhfmd.supabase.co/rest/v1';
  static const String _supabaseAnonKey =
      'sb_publishable_32ZB9GOUszYzOFokSvHODA_IpnFuTX8';

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: _supabaseRestBase,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {
        'apikey': _supabaseAnonKey,
        'Authorization': 'Bearer $_supabaseAnonKey',
      },
    ),
  );

  static bool isRowDeleted(Map<String, dynamic> row) {
    final val = row['is_deleted'];
    if (val is bool) return val;
    if (val is num) return val != 0;
    final text = val?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1';
  }

  /// Parses the `items` field from a Supabase `sales` row into normalized maps.
  static List<Map<String, dynamic>> parseSaleItems(dynamic rawItems) {
    dynamic decoded = rawItems;
    if (rawItems is String) {
      final trimmed = rawItems.trim();
      if (trimmed.isEmpty) return const [];
      try {
        decoded = jsonDecode(trimmed);
      } catch (_) {
        return const [];
      }
    }
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  /// Parses comma-separated or JSON array fields like `barcodes` / `active_payment_methods`.
  static List<String> parseStringList(dynamic rawValue) {
    if (rawValue == null) return const [];
    if (rawValue is List) {
      return rawValue.map((e) => e.toString()).toList();
    }
    final text = rawValue.toString().trim();
    if (text.isEmpty || text == 'null') return const [];
    if (text.startsWith('[')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
    return [text];
  }

  /// Loads all shops from Firestore `business_profiles` (`pos-system-1-49ec7`).
  Future<List<InspectedShopProfile>> fetchAllShops() async {
    final firestore = await PosFirebaseService.getFirestore();
    final snap = await firestore.collection('business_profiles').get();
    final shops =
        snap.docs.map(InspectedShopProfile.fromFirestore).toList();
    shops.sort(
      (a, b) => a.businessName.toLowerCase().compareTo(b.businessName.toLowerCase()),
    );
    return shops;
  }

  /// Live stream of all shops from Firestore `business_profiles` for real-time presence.
  Stream<List<InspectedShopProfile>> watchAllShops() async* {
    final firestore = await PosFirebaseService.getFirestore();
    yield* firestore.collection('business_profiles').snapshots().map((snap) {
      final shops =
          snap.docs.map(InspectedShopProfile.fromFirestore).toList();
      shops.sort(
        (a, b) => a.businessName.toLowerCase().compareTo(b.businessName.toLowerCase()),
      );
      return shops;
    });
  }

  Future<SupabaseTableResult> _queryShopTable({
    required String table,
    required String shopId,
    String? orderBy,
    int limit = 500,
  }) async {
    try {
      final params = <String, dynamic>{
        'select': '*',
        'shop_id': 'eq.$shopId',
        'limit': limit,
      };
      if (orderBy != null && orderBy.isNotEmpty) {
        params['order'] = '$orderBy.desc';
      }
      final res = await _dio.get(
        '/$table',
        queryParameters: params,
        options: Options(headers: const {'Prefer': 'count=exact'}),
      );

      final rows = res.data is List
          ? (res.data as List)
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList()
          : <Map<String, dynamic>>[];

      int totalCount = rows.length;
      final contentRange = res.headers.value('content-range') ?? '';
      final slashIdx = contentRange.lastIndexOf('/');
      if (slashIdx != -1) {
        totalCount =
            int.tryParse(contentRange.substring(slashIdx + 1)) ?? rows.length;
      }

      return SupabaseTableResult(rows: rows, totalCount: totalCount);
    } catch (e) {
      return SupabaseTableResult(
        rows: const [],
        totalCount: 0,
        error: e.toString(),
      );
    }
  }

  /// Sends a dedicated one-way remote `forceUploadRequestedAt` signal to the
  /// shop's Firestore `business_profiles/{shopId}` document so ProTech Manager
  /// on the Shop PC runs `forceUploadAllData()` (clear this shop's old Supabase
  /// rows and re-upload from local MySQL, PC -> Cloud only).
  ///
  /// Intentionally does NOT write `forceSyncRequestedAt` so older ProTech
  /// Manager builds (such as v1.0.30) will never run two-way `_pullFromCloud`.
  Future<void> requestRemoteForceUpload(String shopId) async {
    final firestore = await PosFirebaseService.getFirestore();
    await firestore.collection('business_profiles').doc(shopId).set({
      'forceUploadRequestedAt': FieldValue.serverTimestamp(),
      'forceUploadRequestedBy': 'auraaxon_manager',
    }, SetOptions(merge: true));
  }

  /// Fetches all 5 Supabase tables strictly filtered by `shop_id=eq.<shopId>`.
  Future<ShopCloudSnapshot> inspectShop(String shopId) async {
    final results = await Future.wait([
      _queryShopTable(table: 'sales', shopId: shopId, orderBy: 'sale_time'),
      _queryShopTable(table: 'repairs', shopId: shopId, orderBy: 'repair_date'),
      _queryShopTable(table: 'customers', shopId: shopId, orderBy: 'id'),
      _queryShopTable(table: 'products', shopId: shopId, orderBy: 'id'),
      _queryShopTable(table: 'settings', shopId: shopId, orderBy: 'id', limit: 10),
    ]);

    return ShopCloudSnapshot(
      shopId: shopId,
      fetchedAt: DateTime.now(),
      sales: results[0],
      repairs: results[1],
      customers: results[2],
      products: results[3],
      settings: results[4],
    );
  }
}
