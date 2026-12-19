/// Business details stored for the administrator's rice trading business.
class BusinessInfo {
  const BusinessInfo({
    required this.name,
    required this.address,
    required this.contactNumber,
  });

  static const BusinessInfo empty = BusinessInfo(
    name: '',
    address: '',
    contactNumber: '',
  );

  final String name;
  final String address;
  final String contactNumber;

  factory BusinessInfo.fromMap(Map<String, dynamic> map) {
    return BusinessInfo(
      name: _string(map['name']),
      address: _string(map['address']),
      contactNumber: _string(map['contactNumber']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name.trim(),
      'address': address.trim(),
      'contactNumber': contactNumber.trim(),
    };
  }
}

String _string(Object? value) => value is String ? value.trim() : '';
