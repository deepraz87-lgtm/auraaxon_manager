import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../protech_manager/services/pos_firebase_service.dart';
import 'product_api_service.dart';
import 'product_model.dart';

const List<String> defaultHardwareTypes = [
  'POS Terminal',
  'Thermal Printer',
  'Barcode Scanner',
  'Cash Drawer',
  'CCTV / Security',
  'Networking',
  'Accessory',
  'Bundle',
  'Other',
];

// Live stream of Hardware Types from shared pos-system-1-49ec7 (default + custom)
final hardwareTypesStreamProvider = StreamProvider<List<String>>((ref) async* {
  final firestore = await PosFirebaseService.getFirestore();
  yield* firestore.collection('hardware_types').snapshots().map((snapshot) {
    final List<String> merged = List<String>.from(defaultHardwareTypes);
    final seenLower = merged.map((e) => e.toLowerCase()).toSet();

    final custom = <String>[];
    for (final doc in snapshot.docs) {
      final name = (doc.data()['name'] ?? doc.id).toString().trim();
      if (name.isNotEmpty && !seenLower.contains(name.toLowerCase())) {
        seenLower.add(name.toLowerCase());
        custom.add(name);
      }
    }
    custom.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final otherIdx = merged.indexOf('Other');
    if (otherIdx != -1) {
      merged.insertAll(otherIdx, custom);
    } else {
      merged.addAll(custom);
    }
    return merged;
  });
});

// Live stream of products from shared pos-system-1-49ec7 (AuraAxon Website source)
final productStreamProvider = StreamProvider<List<ProductModel>>((ref) async* {
  final apiService = ref.read(productApiServiceProvider);
  // Best-effort startup reconciliation so legacy products in either Firebase project match.
  try {
    await apiService.syncCatalogBetweenProjects();
  } catch (e) {
    debugPrint('Initial catalog sync notice: $e');
  }

  final firestore = await PosFirebaseService.getFirestore();
  yield* firestore.collection('products').snapshots().map((snapshot) {
    final List<ProductModel> products = [];
    for (final doc in snapshot.docs) {
      try {
        final data = ProductApiService.normalizeDocument(doc.id, doc.data());
        products.add(ProductModel.fromJson(data));
      } catch (e) {
        debugPrint('Skipping document ${doc.id} due to error: $e');
      }
    }
    products.sort((a, b) {
      if (a.featured != b.featured) return a.featured ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return products;
  });
});

class ProductController {
  final ProductApiService apiService;

  ProductController(this.apiService);

  Future<void> addProduct({
    required String name,
    String version = '',
    required String category,
    String status = 'Active',
    required double price,
    double monthlyFee = 0.0,
    required String description,
    String imageUrl = '',
    bool showOnWebsite = true,
    bool featured = false,
    List<String> features = const [],
    List<String> platforms = const [],
    String licenseType = 'One-Time + Monthly',
    String downloadUrl = '',
    String changelog = '',
    int? maxSlots,
    String brand = '',
    String modelNumber = '',
    String sku = '',
    String subCategory = '',
    int stockQty = 0,
    String warranty = '',
    String specs = '',
    String condition = 'Brand New',
    List<Map<String, dynamic>> variants = const [],
  }) async {
    final normalizedCategory =
        category.trim().toLowerCase() == 'software' ? 'Software' : 'Hardware';
    final prefix = normalizedCategory == 'Software' ? 'SW' : 'HW';
    final newId = '$prefix-PRD-${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();

    final productData = <String, dynamic>{
      'id': newId,
      'name': name,
      'version': version,
      'status': status,
      'releaseDate': now.toIso8601String().split('T').first,
      'updatedAt': now.toUtc().toIso8601String(),
      'category': normalizedCategory,
      'price': price,
      'monthly_fee': monthlyFee,
      'description': description,
      'image_url': imageUrl,
      'showOnWebsite': showOnWebsite,
      'featured': featured,
      'features': features.where((f) => f.trim().isNotEmpty).toList(),
      'platforms': platforms,
      'licenseType': licenseType,
      'downloadUrl': downloadUrl,
      'changelog': changelog,
      'maxSlots': (maxSlots != null && maxSlots > 0) ? maxSlots : null,
      'brand': brand,
      'modelNumber': modelNumber,
      'sku': sku,
      'subCategory': subCategory,
      'stock': stockQty,
      'stockQty': stockQty,
      'warranty': warranty,
      'specs': specs,
      'condition': condition,
      'variants': variants,
    };

    await apiService.addProduct(productData);
  }

  Future<void> deleteProduct(String id) async {
    await apiService.deleteProduct(id);
  }

  Future<void> updateProduct(String id, Map<String, dynamic> data) async {
    await apiService.updateProduct(id, data);
  }

  Future<void> setWebsiteVisibility(String id, bool showOnWebsite) async {
    await apiService.updateProduct(id, {'showOnWebsite': showOnWebsite});
  }

  Future<void> setFeatured(String id, bool featured) async {
    await apiService.updateProduct(id, {'featured': featured});
  }

  Future<String> addHardwareType(String rawName) async {
    return apiService.addHardwareType(rawName);
  }

  Future<({int pushedToPos, int pulledToManager})> syncCatalogBetweenProjects() {
    return apiService.syncCatalogBetweenProjects();
  }
}

final productControllerProvider = Provider<ProductController>((ref) {
  final apiService = ref.read(productApiServiceProvider);
  return ProductController(apiService);
});
