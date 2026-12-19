import 'package:castigrain/models/business_info.dart';
import 'package:castigrain/services/business_info_repository.dart';

/// In-memory business information repository for widget tests.
class FakeBusinessInfoRepository implements BusinessInfoRepository {
  FakeBusinessInfoRepository({this.info});

  BusinessInfo? info;
  int saveCount = 0;
  Object? fetchError;
  Object? saveError;

  @override
  Future<BusinessInfo?> fetchBusinessInfo() async {
    final error = fetchError;
    if (error != null) throw error;
    return info;
  }

  @override
  Future<void> saveBusinessInfo(BusinessInfo info) async {
    final error = saveError;
    if (error != null) throw error;
    this.info = info;
    saveCount++;
  }
}
