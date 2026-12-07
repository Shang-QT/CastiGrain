import 'dart:async';

import 'package:castigrain/models/supplier.dart';
import 'package:castigrain/services/supplier_repository.dart';

class FakeSupplierRepository implements SupplierRepository {
  FakeSupplierRepository({List<Supplier>? suppliers})
    : _suppliers = [...?suppliers];

  factory FakeSupplierRepository.seeded() {
    final now = DateTime(2026, 12, 5, 9, 30);
    return FakeSupplierRepository(
      suppliers: [
        Supplier(
          id: 'sup1',
          name: 'Bulacan Rice Mill',
          contactPerson: 'Maria Santos',
          phone: '0917 555 0100',
          address: 'Meycauayan, Bulacan',
          isArchived: false,
          createdAt: now,
          updatedAt: now,
        ),
        Supplier(
          id: 'sup2',
          name: 'Central Luzon Grains',
          contactPerson: 'Jose Cruz',
          phone: '0918 555 0200',
          address: 'San Fernando, Pampanga',
          isArchived: false,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
  }

  final List<Supplier> _suppliers;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _counter = 100;

  @override
  Stream<List<Supplier>> watchSuppliers({bool includeArchived = false}) async* {
    yield _snapshot(includeArchived);
    await for (final _ in _changes.stream) {
      yield _snapshot(includeArchived);
    }
  }

  @override
  Future<String> addSupplier(SupplierDraft draft) async {
    if (draft.name.trim().isEmpty) {
      throw const SupplierException('Supplier name is required.');
    }
    final now = DateTime.now();
    final id = 'sup${_counter++}';
    _suppliers.add(
      Supplier(
        id: id,
        name: draft.name.trim(),
        contactPerson: _text(draft.contactPerson),
        phone: _text(draft.phone),
        address: _text(draft.address),
        isArchived: false,
        createdAt: now,
        updatedAt: now,
      ),
    );
    _notify();
    return id;
  }

  @override
  Future<void> updateSupplier({
    required String supplierId,
    required SupplierDraft draft,
  }) async {
    if (draft.name.trim().isEmpty) {
      throw const SupplierException('Supplier name is required.');
    }
    final index = _suppliers.indexWhere(
      (supplier) => supplier.id == supplierId,
    );
    if (index == -1) throw const SupplierException('Supplier not found.');
    final existing = _suppliers[index];
    _suppliers[index] = Supplier(
      id: existing.id,
      name: draft.name.trim(),
      contactPerson: _text(draft.contactPerson),
      phone: _text(draft.phone),
      address: _text(draft.address),
      isArchived: existing.isArchived,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
    );
    _notify();
  }

  @override
  Future<void> setArchived({
    required String supplierId,
    required bool archived,
  }) async {
    final index = _suppliers.indexWhere(
      (supplier) => supplier.id == supplierId,
    );
    if (index == -1) throw const SupplierException('Supplier not found.');
    final existing = _suppliers[index];
    _suppliers[index] = Supplier(
      id: existing.id,
      name: existing.name,
      contactPerson: existing.contactPerson,
      phone: existing.phone,
      address: existing.address,
      isArchived: archived,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
    );
    _notify();
  }

  Supplier? findSupplier(String supplierId) {
    for (final supplier in _suppliers) {
      if (supplier.id == supplierId) return supplier;
    }
    return null;
  }

  List<Supplier> get suppliers => List.unmodifiable(_suppliers);

  List<Supplier> _snapshot(bool includeArchived) {
    final values = _suppliers
        .where((supplier) => includeArchived || !supplier.isArchived)
        .toList();
    values.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return values;
  }

  String? _text(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }
}
