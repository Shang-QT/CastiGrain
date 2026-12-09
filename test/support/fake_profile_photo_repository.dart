import 'dart:typed_data';

import 'package:castigrain/services/profile_photo_repository.dart';

/// In-memory profile photo uploader for widget tests.
class FakeProfilePhotoRepository implements ProfilePhotoRepository {
  FakeProfilePhotoRepository({this.url = 'https://example.com/profile.jpg'});

  final String url;
  final List<Uint8List> uploads = [];
  int uploadCount = 0;

  @override
  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    uploadCount++;
    uploads.add(bytes);
    return url;
  }
}
