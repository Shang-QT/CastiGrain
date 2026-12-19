import '../models/business_info.dart';

/// Thrown when business information cannot be saved.
class BusinessInfoException implements Exception {
  const BusinessInfoException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Storage for the single business information document used by Admin Settings.
abstract class BusinessInfoRepository {
  Future<BusinessInfo?> fetchBusinessInfo();

  Future<void> saveBusinessInfo(BusinessInfo info);
}
