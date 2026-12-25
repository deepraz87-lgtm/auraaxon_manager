import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import '../../protech_manager/services/pos_firebase_service.dart';

class CustomerAppShop {
  final String id;
  final String name;
  final String businessType;
  final String phone;
  final String email;
  final String address;
  final bool isLicenseActive;
  final bool showInCustomerApp;

  const CustomerAppShop({
    required this.id,
    required this.name,
    required this.businessType,
    required this.phone,
    required this.email,
    required this.address,
    required this.isLicenseActive,
    required this.showInCustomerApp,
  });

  factory CustomerAppShop.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final isActive = data.containsKey('isActive')
        ? data['isActive'] == true
        : (data['status']?.toString() == 'active' ||
            data['status']?.toString() == 'approved' ||
            !data.containsKey('status'));
    final visible = data['showInCustomerApp'] != false;

    return CustomerAppShop(
      id: doc.id,
      name: (data['businessName'] ?? data['shopName'] ?? 'Unnamed Shop')
          .toString()
          .trim(),
      businessType: (data['businessType'] ?? 'General').toString().trim(),
      phone: (data['phone'] ?? '').toString().trim(),
      email: (data['email'] ?? '').toString().trim(),
      address: (data['address'] ?? '').toString().trim(),
      isLicenseActive: isActive,
      showInCustomerApp: visible,
    );
  }
}

class CustomerAppConfig {
  final bool maintenanceMode;
  final String announcementBanner;
  final String supportPhone;
  final String latestAndroidVersion;
  final String androidApkUrl;

  const CustomerAppConfig({
    this.maintenanceMode = false,
    this.announcementBanner = '',
    this.supportPhone = '',
    this.latestAndroidVersion = '1.0.0',
    this.androidApkUrl = '',
  });

  factory CustomerAppConfig.fromMap(Map<String, dynamic>? data) {
    if (data == null) return const CustomerAppConfig();
    return CustomerAppConfig(
      maintenanceMode: data['maintenanceMode'] == true,
      announcementBanner: (data['announcementBanner'] ?? '').toString(),
      supportPhone: (data['supportPhone'] ?? '').toString(),
      latestAndroidVersion:
          (data['latestAndroidVersion'] ?? '1.0.0').toString(),
      androidApkUrl: (data['androidApkUrl'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'maintenanceMode': maintenanceMode,
        'announcementBanner': announcementBanner.trim(),
        'supportPhone': supportPhone.trim(),
        'latestAndroidVersion': latestAndroidVersion.trim(),
        'androidApkUrl': androidApkUrl.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

class CustomerEcosystemMetrics {
  final int totalCustomers;
  final int totalSales;
  final int totalRepairs;
  final int totalCatalogProducts;

  const CustomerEcosystemMetrics({
    required this.totalCustomers,
    required this.totalSales,
    required this.totalRepairs,
    required this.totalCatalogProducts,
  });
}

class CustomerLookupResult {
  final String normalizedPhone;
  final String displayName;
  final List<Map<String, dynamic>> customerRecords;
  final List<Map<String, dynamic>> receipts;
  final List<Map<String, dynamic>> repairs;

  const CustomerLookupResult({
    required this.normalizedPhone,
    required this.displayName,
    required this.customerRecords,
    required this.receipts,
    required this.repairs,
  });

  double get totalSpent => receipts.fold<double>(0.0, (sum, r) {
        final v = double.tryParse(
              (r['total'] ?? r['grand_total'] ?? r['amount'] ?? '0').toString(),
            ) ??
            0.0;
        return sum + v;
      });

  int get estimatedLoyaltyPoints => (totalSpent / 100).floor();

  int get activeRepairsCount => repairs.where((r) {
        final s = (r['status'] ?? '').toString().toLowerCase();
        return !s.contains('deliver') &&
            !s.contains('complete') &&
            !s.contains('collect');
      }).length;

  Set<String> get shopIds => {
        ...customerRecords
            .map((e) => (e['shop_id'] ?? '').toString().trim())
            .where((e) => e.isNotEmpty),
        ...receipts
            .map((e) => (e['shop_id'] ?? '').toString().trim())
            .where((e) => e.isNotEmpty),
        ...repairs
            .map((e) => (e['shop_id'] ?? '').toString().trim())
            .where((e) => e.isNotEmpty),
      };
}

class CustomerAppService {
  static const String liveAppUrl = 'https://protech-customer.web.app';
  static const String firebaseProjectId = 'protech-customer';
  static const String androidPackageName = 'com.protech.protech_customer';
  static const String _supabaseRestBase =
      'https://phjjotipbdovmmhdhfmd.supabase.co/rest/v1';
  static const String _supabaseAnonKey =
      'sb_publishable_32ZB9GOUszYzOFokSvHODA_IpnFuTX8';

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: _supabaseRestBase,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 12),
      headers: const {
        'apikey': _supabaseAnonKey,
        'Authorization': 'Bearer $_supabaseAnonKey',
      },
    ),
  );

  static String normalizePhoneCore(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 9) {
      return digits.substring(digits.length - 9);
    }
    return digits;
  }

  static String buildCustomerAppLink({
    String? shopId,
    String? tab,
    String? phone,
    String? code,
  }) {
    final params = <String, String>{};
    if (shopId != null && shopId.trim().isNotEmpty) {
      params['shop'] = shopId.trim();
    }
    if (tab != null && tab.trim().isNotEmpty && tab != 'home') {
      params['tab'] = tab.trim();
    }
    if (phone != null && phone.trim().isNotEmpty) {
      params['phone'] = phone.trim();
    }
    if (code != null && code.trim().isNotEmpty) {
      params['code'] = code.trim();
    }
    final uri = Uri.parse(liveAppUrl).replace(
      queryParameters: params.isEmpty ? null : params,
    );
    return uri.toString();
  }

  Stream<List<CustomerAppShop>> watchShops() async* {
    final firestore = await PosFirebaseService.getFirestore();
    yield* firestore.collection('business_profiles').snapshots().map((snap) {
      final list = snap.docs
          .map((d) => CustomerAppShop.fromDoc(d))
          .where((s) => s.id != 'default_shop')
          .toList();
      list.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return list;
    });
  }

  Future<void> setShopVisibility(String shopId, bool visible) async {
    final firestore = await PosFirebaseService.getFirestore();
    await firestore.collection('business_profiles').doc(shopId).set({
      'showInCustomerApp': visible,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<CustomerAppConfig> watchAppConfig() async* {
    final firestore = await PosFirebaseService.getFirestore();
    yield* firestore
        .collection('app_config')
        .doc('protech_customer')
        .snapshots()
        .map((doc) => CustomerAppConfig.fromMap(doc.data()));
  }

  Future<void> saveAppConfig(CustomerAppConfig config) async {
    final firestore = await PosFirebaseService.getFirestore();
    await firestore
        .collection('app_config')
        .doc('protech_customer')
        .set(config.toMap(), SetOptions(merge: true));
  }

  Future<int> _fetchTableCount(String table) async {
    try {
      final res = await _dio.get(
        '/$table',
        queryParameters: {'select': 'id', 'limit': 1},
        options: Options(headers: const {'Prefer': 'count=exact'}),
      );
      final contentRange = res.headers.value('content-range') ?? '';
      final slashIdx = contentRange.lastIndexOf('/');
      if (slashIdx != -1) {
        return int.tryParse(contentRange.substring(slashIdx + 1)) ?? 0;
      }
      if (res.data is List) return (res.data as List).length;
    } catch (_) {}
    return 0;
  }

  Future<CustomerEcosystemMetrics> fetchEcosystemMetrics() async {
    final counts = await Future.wait([
      _fetchTableCount('customers'),
      _fetchTableCount('sales'),
      _fetchTableCount('repairs'),
      _fetchTableCount('products'),
    ]);
    return CustomerEcosystemMetrics(
      totalCustomers: counts[0],
      totalSales: counts[1],
      totalRepairs: counts[2],
      totalCatalogProducts: counts[3],
    );
  }

  Future<List<Map<String, dynamic>>> _safeQueryByPhone({
    required String table,
    required String phoneCol,
    String? fallbackPhoneCol,
    required String coreDigits,
    String? orderBy,
  }) async {
    Future<List<Map<String, dynamic>>> run(String col) async {
      final params = <String, dynamic>{
        'select': '*',
        col: 'ilike.*$coreDigits*',
        'limit': 50,
      };
      if (orderBy != null) {
        params['order'] = '$orderBy.desc';
      }
      final res = await _dio.get('/$table', queryParameters: params);
      if (res.data is List) {
        return (res.data as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .where((m) => m['is_deleted'] != true && m['is_deleted'] != 1)
            .toList();
      }
      return const [];
    }

    try {
      return await run(phoneCol);
    } catch (_) {
      if (fallbackPhoneCol != null) {
        try {
          return await run(fallbackPhoneCol);
        } catch (_) {}
      }
      return const [];
    }
  }

  Future<CustomerLookupResult> lookupCustomerByPhone(String rawPhone) async {
    final core = normalizePhoneCore(rawPhone);
    if (core.length < 7) {
      return CustomerLookupResult(
        normalizedPhone: core,
        displayName: '',
        customerRecords: const [],
        receipts: const [],
        repairs: const [],
      );
    }

    final results = await Future.wait([
      _safeQueryByPhone(
        table: 'customers',
        phoneCol: 'phone',
        coreDigits: core,
      ),
      _safeQueryByPhone(
        table: 'sales',
        phoneCol: 'customerPhone',
        fallbackPhoneCol: 'customerphone',
        coreDigits: core,
        orderBy: 'sale_time',
      ),
      _safeQueryByPhone(
        table: 'repairs',
        phoneCol: 'phone',
        coreDigits: core,
        orderBy: 'repair_date',
      ),
    ]);

    final customers = results[0];
    final receipts = results[1];
    final repairs = results[2];

    String name = 'Customer';
    for (final c in customers) {
      final n = (c['name'] ?? '').toString().trim();
      if (n.isNotEmpty) {
        name = n;
        break;
      }
    }
    if (name == 'Customer') {
      for (final r in receipts) {
        final n = (r['customerName'] ?? r['customer_name'] ?? '')
            .toString()
            .trim();
        if (n.isNotEmpty) {
          name = n;
          break;
        }
      }
    }

    return CustomerLookupResult(
      normalizedPhone: core,
      displayName: name,
      customerRecords: customers,
      receipts: receipts,
      repairs: repairs,
    );
  }
}
