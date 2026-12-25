import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/business_type_model.dart';
import '../services/pos_firebase_service.dart';

final businessTypeStreamProvider = StreamProvider<List<BusinessTypeModel>>((ref) async* {
  final firestore = await PosFirebaseService.getFirestore();
  yield* firestore.collection('business_types').snapshots().map((snapshot) {
    return snapshot.docs.map((doc) => BusinessTypeModel.fromJson(doc.id, doc.data())).toList();
  });
});

class BusinessTypeController {
  Future<void> addBusinessType(BusinessTypeModel businessType) async {
    try {
      final firestore = await PosFirebaseService.getFirestore();
      await firestore.collection('business_types').doc(businessType.name).set(businessType.toJson());
    } catch (e) {
      print('Error adding business type: $e');
      rethrow;
    }
  }

  Future<int> updateBusinessType(BusinessTypeModel businessType) async {
    try {
      final firestore = await PosFirebaseService.getFirestore();
      await firestore
          .collection('business_types')
          .doc(businessType.id)
          .set(businessType.toJson(), SetOptions(merge: true));

      // Propagate updated allowedTabs to all existing ProTech Manager business_profiles
      // that belong to this business type (matching by name, id, or categoryId).
      final matchValues = <String>{
        businessType.name,
        businessType.id,
        if (businessType.categoryId.isNotEmpty) businessType.categoryId,
      }.where((v) => v.trim().isNotEmpty).toList();

      if (matchValues.isEmpty) return 0;

      final profilesSnap = await firestore
          .collection('business_profiles')
          .where('businessType', whereIn: matchValues)
          .get();

      if (profilesSnap.docs.isEmpty) return 0;

      const int batchLimit = 450;
      for (var i = 0; i < profilesSnap.docs.length; i += batchLimit) {
        final end = (i + batchLimit < profilesSnap.docs.length)
            ? i + batchLimit
            : profilesSnap.docs.length;
        final batch = firestore.batch();
        for (final doc in profilesSnap.docs.sublist(i, end)) {
          batch.update(doc.reference, {
            'allowedTabs': businessType.allowedTabs,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }

      return profilesSnap.docs.length;
    } catch (e) {
      print('Error updating business type: $e');
      rethrow;
    }
  }

  Future<void> deleteBusinessType(String id) async {
    try {
      final firestore = await PosFirebaseService.getFirestore();
      await firestore.collection('business_types').doc(id).delete();
    } catch (e) {
      print('Error deleting business type: $e');
      rethrow;
    }
  }
}

final businessTypeControllerProvider = Provider<BusinessTypeController>((ref) {
  return BusinessTypeController();
});
