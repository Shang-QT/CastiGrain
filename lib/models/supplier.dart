import 'package:cloud_firestore/cloud_firestore.dart';

/// A supplier that purchases can be recorded against.
///
/// Suppliers are maintained from Admin Settings. Purchase screens only read
/// this collection so an administrator can never create a supplier from the
/// purchase workflow by mistake.
class Supplier {
  const Supplier({
    required this.id,
    required this.name,
    required this.isArchived,
    required this.createdAt,
    required this.updatedAt,
    this.contactPerson,
    this.phone,
    this.address,
  });

  final String id;
  final String name;
  final String? contactPerson;
  final String? phone;
  final String? address;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Supplier.fromMap(String id, Map<String, dynamic> map) {
    final name = _readName(map);
    return Supplier(
      id: id,
      name: name,
      contactPerson: _readOptionalString(
        map['contactPerson'] ?? map['contactName'],
      ),
      phone: _readOptionalString(map['phone']),
      address: _readOptionalString(map['address']),
      isArchived: map['isArchived'] == true,
      createdAt: _readDateTime(map['createdAt']),
      updatedAt: _readDateTime(map['updatedAt']),
    );
  }
}

/// Values submitted by Admin Settings when creating or editing a supplier.
class SupplierDraft {
  const SupplierDraft({
    required this.name,
    this.contactPerson,
    this.phone,
    this.address,
  });

  final String name;
  final String? contactPerson;
  final String? phone;
  final String? address;
}

String _readName(Map<String, dynamic> map) {
  final name = _readOptionalString(map['name']);
  if (name != null) return name;
  final first = _readOptionalString(map['firstName']) ?? '';
  final last = _readOptionalString(map['lastName']) ?? '';
  final combined = '$first $last'.trim();
  if (combined.isNotEmpty) return combined;
  return _readOptionalString(map['contactName']) ?? '';
}

String? _readOptionalString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime _readDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
