import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/supplier.dart';
import 'supplier_repository.dart';

/// Firestore-backed supplier storage used by Admin Settings.
class FirestoreSupplierRepository implements SupplierRepository {
  FirestoreSupplierRepository({this.firestore});

  static const String suppliersCollection = 'suppliers';

  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _suppliers =>
      _db.collection(suppliersCollection);

  @override
  Stream<List<Supplier>> watchSuppliers({bool includeArchived = false}) {
    final query = includeArchived
        ? _suppliers
        : _suppliers.where('isArchived', isEqualTo: false);
    return query.snapshots().map((snapshot) {
      final suppliers = snapshot.docs
          .map((doc) => Supplier.fromMap(doc.id, doc.data()))
          .where((supplier) => supplier.name.isNotEmpty)
          .toList();
      suppliers.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return suppliers;
    });
  }

  @override
  Future<String> addSupplier(SupplierDraft draft) async {
    final name = _requireName(draft.name);
    final ref = _suppliers.doc();
    await ref.set({
      'name': name,
      'contactPerson': _optionalText(draft.contactPerson),
      'phone': _optionalText(draft.phone),
      'address': _optionalText(draft.address),
      'isArchived': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  @override
  Future<void> updateSupplier({
    required String supplierId,
    required SupplierDraft draft,
  }) async {
    final name = _requireName(draft.name);
    await _suppliers.doc(supplierId).update({
      'name': name,
      'contactPerson': _optionalText(draft.contactPerson),
      'phone': _optionalText(draft.phone),
      'address': _optionalText(draft.address),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> setArchived({
    required String supplierId,
    required bool archived,
  }) async {
    await _suppliers.doc(supplierId).update({
      'isArchived': archived,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  String _requireName(String value) {
    final name = value.trim();
    if (name.isEmpty) {
      throw const SupplierException('Supplier name is required.');
    }
    if (name.length > 160) {
      throw const SupplierException('Supplier name is too long.');
    }
    return name;
  }

  String? _optionalText(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
