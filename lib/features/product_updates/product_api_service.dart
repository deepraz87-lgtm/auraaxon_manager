import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../protech_manager/services/pos_firebase_service.dart';
import 'product_model.dart';

/// Dual-sync product service:
/// - Primary / Website catalog: `pos-system-1-49ec7` (via [PosFirebaseService])
/// - Secondary / Manager mirror: `auraaxon-manager` (default [FirebaseFirestore.instance])
class ProductApiService {
  final FirebaseFirestore _managerFirestore = FirebaseFirestore.instance;

  Future<FirebaseFirestore> _getPosFirestore() => PosFirebaseService.getFirestore();

  static Map<String, dynamic> normalizeDocument(
    String docId,
    Map<String, dynamic> raw,
  ) {
    final data = Map<String, dynamic>.from(raw);
    if (data['id'] == null || data['id'].toString().trim().isEmpty) {
      data['id'] = docId;
    }
    final rawUpdatedAt = data['updatedAt'] ?? data['updated_at'];
    if (rawUpdatedAt is Timestamp) {
      data['updatedAt'] = rawUpdatedAt.toDate().toUtc().toIso8601String();
    }
    return data;
  }

  /// Ensures canonical fields expected by both AuraAxon Manager and AuraAxon Website.
  Map<String, dynamic> _prepareWritePayload(
    Map<String, dynamic> data, {
    required bool isCreate,
  }) {
    final payload = Map<String, dynamic>.from(data);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    payload['updatedAt'] = nowIso;

    if (isCreate) {
      payload.putIfAbsent('showOnWebsite', () => true);
      payload.putIfAbsent('featured', () => false);
      payload.putIfAbsent('features', () => <String>[]);
      payload.putIfAbsent(
        'releaseDate',
        () => DateTime.now().toIso8601String().split('T').first,
      );
    }

    if (payload.containsKey('stockQty') && !payload.containsKey('stock')) {
      payload['stock'] = payload['stockQty'];
    } else if (payload.containsKey('stock') && !payload.containsKey('stockQty')) {
      payload['stockQty'] = payload['stock'];
    }

    return payload;
  }

  Future<List<ProductModel>> getProducts() async {
    try {
      final posDb = await _getPosFirestore();
      final snapshot = await posDb.collection('products').get();
      return snapshot.docs
          .map((doc) => ProductModel.fromJson(normalizeDocument(doc.id, doc.data())))
          .toList();
    } catch (e) {
      debugPrint('Error fetching products from pos-system-1-49ec7: $e');
      rethrow;
    }
  }

  Future<void> addProduct(Map<String, dynamic> productData) async {
    final id = productData['id']?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw ArgumentError('Product ID cannot be empty.');
    }

    final payload = _prepareWritePayload(productData, isCreate: true);
    final posDb = await _getPosFirestore();

    // Primary write: shared pos-system-1-49ec7 (AuraAxon Website source)
    await posDb.collection('products').doc(id).set(payload);

    // Secondary dual-sync mirror: auraaxon-manager
    try {
      await _managerFirestore.collection('products').doc(id).set(payload);
    } catch (e) {
      debugPrint('Secondary auraaxon-manager mirror add warning ($id): $e');
    }
  }

  Future<void> updateProduct(String id, Map<String, dynamic> data) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('Product ID cannot be empty.');
    }

    final payload = _prepareWritePayload(data, isCreate: false);
    final posDb = await _getPosFirestore();

    // Primary update: shared pos-system-1-49ec7
    await posDb
        .collection('products')
        .doc(cleanId)
        .set(payload, SetOptions(merge: true));

    // Secondary dual-sync mirror: auraaxon-manager
    try {
      await _managerFirestore
          .collection('products')
          .doc(cleanId)
          .set({'id': cleanId, ...payload}, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Secondary auraaxon-manager mirror update warning ($cleanId): $e');
    }
  }

  Future<void> deleteProduct(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return;

    final posDb = await _getPosFirestore();
    await posDb.collection('products').doc(cleanId).delete();

    try {
      await _managerFirestore.collection('products').doc(cleanId).delete();
    } catch (e) {
      debugPrint('Secondary auraaxon-manager mirror delete warning ($cleanId): $e');
    }
  }

  Future<String> addHardwareType(String rawName) async {
    final cleanName = rawName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Hardware type name cannot be empty.');
    }
    final docId = cleanName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final safeId =
        docId.isNotEmpty ? docId : 'type_${DateTime.now().millisecondsSinceEpoch}';

    final payload = <String, dynamic>{
      'name': cleanName,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };

    final posDb = await _getPosFirestore();
    await posDb
        .collection('hardware_types')
        .doc(safeId)
        .set(payload, SetOptions(merge: true));

    try {
      await _managerFirestore
          .collection('hardware_types')
          .doc(safeId)
          .set(payload, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Secondary auraaxon-manager hardware_type warning ($safeId): $e');
    }

    return cleanName;
  }

  /// Additive-only reconciliation between `pos-system-1-49ec7` and `auraaxon-manager`
  /// so legacy items created on either project appear in both without overwriting edits.
  Future<({int pushedToPos, int pulledToManager})> syncCatalogBetweenProjects() async {
    final posDb = await _getPosFirestore();
    final posSnap = await posDb.collection('products').get();
    final mgrSnap = await _managerFirestore.collection('products').get();

    final posDocs = {for (final d in posSnap.docs) d.id: d.data()};
    final mgrDocs = {for (final d in mgrSnap.docs) d.id: d.data()};

    int pushedToPos = 0;
    int pulledToManager = 0;

    for (final entry in mgrDocs.entries) {
      if (!posDocs.containsKey(entry.key)) {
        final model = ProductModel.fromJson(
          normalizeDocument(entry.key, entry.value),
        );
        final payload = _prepareWritePayload(model.toJson(), isCreate: true);
        await posDb
            .collection('products')
            .doc(entry.key)
            .set(payload, SetOptions(merge: true));
        pushedToPos++;
      }
    }

    for (final entry in posDocs.entries) {
      if (!mgrDocs.containsKey(entry.key)) {
        final model = ProductModel.fromJson(
          normalizeDocument(entry.key, entry.value),
        );
        final payload = _prepareWritePayload(model.toJson(), isCreate: true);
        await _managerFirestore
            .collection('products')
            .doc(entry.key)
            .set(payload, SetOptions(merge: true));
        pulledToManager++;
      }
    }

    return (pushedToPos: pushedToPos, pulledToManager: pulledToManager);
  }
}

final productApiServiceProvider = Provider<ProductApiService>((ref) {
  return ProductApiService();
});
