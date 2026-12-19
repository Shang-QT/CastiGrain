import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/business_info.dart';
import 'business_info_repository.dart';

/// Firestore-backed business information stored at `settings/business`.
///
/// This collection is separate from existing inventory, sales, purchase, and
/// customer collections so business settings cannot affect operational data.
class FirestoreBusinessInfoRepository implements BusinessInfoRepository {
  FirestoreBusinessInfoRepository({this.firestore});

  static const String settingsCollection = 'settings';
  static const String businessDocument = 'business';

  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _business =>
      _db.collection(settingsCollection).doc(businessDocument);

  @override
  Future<BusinessInfo?> fetchBusinessInfo() async {
    final snapshot = await _business.get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;
    return BusinessInfo.fromMap(data);
  }

  @override
  Future<void> saveBusinessInfo(BusinessInfo info) async {
    final name = info.name.trim();
    final address = info.address.trim();
    final contactNumber = info.contactNumber.trim();

    if (name.isEmpty) {
      throw const BusinessInfoException('Business name is required.');
    }
    if (name.length > 160) {
      throw const BusinessInfoException('Business name is too long.');
    }
    if (address.isEmpty) {
      throw const BusinessInfoException('Business address is required.');
    }
    if (address.length > 300) {
      throw const BusinessInfoException('Business address is too long.');
    }
    if (contactNumber.isEmpty) {
      throw const BusinessInfoException('Business contact number is required.');
    }
    if (contactNumber.length > 40) {
      throw const BusinessInfoException('Business contact number is too long.');
    }

    await _business.set({
      'name': name,
      'address': address,
      'contactNumber': contactNumber,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
