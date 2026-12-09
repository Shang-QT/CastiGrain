import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Cloudinary account used for profile photo uploads.
///
/// These values can be overridden at build time:
/// `--dart-define=CLOUDINARY_CLOUD_NAME=...`
/// `--dart-define=CLOUDINARY_UPLOAD_PRESET=...`
///
/// The preset must be an **unsigned** upload preset. Never embed a Cloudinary
/// API secret in the app.
abstract final class CloudinaryConfig {
  static const String cloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'qcelhqpe',
  );
  static const String uploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'castigrain',
  );
}

/// Uploads customer profile images and returns a public image URL.
abstract class ProfilePhotoRepository {
  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  });
}

/// Raised when Cloudinary rejects or cannot complete an upload.
class ProfilePhotoException implements Exception {
  const ProfilePhotoException(this.message);

  final String message;

  @override
  String toString() => 'ProfilePhotoException: $message';
}

/// Uploads profile images to Cloudinary using an unsigned upload preset.
class CloudinaryProfilePhotoRepository implements ProfilePhotoRepository {
  CloudinaryProfilePhotoRepository({
    http.Client? client,
    String? cloudName,
    String? uploadPreset,
  }) : _client = client ?? http.Client(),
       _cloudName = cloudName ?? CloudinaryConfig.cloudName,
       _uploadPreset = uploadPreset ?? CloudinaryConfig.uploadPreset;

  final http.Client _client;
  final String _cloudName;
  final String _uploadPreset;

  @override
  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    if (uid.trim().isEmpty) {
      throw const ProfilePhotoException(
        'A signed-in account is required to upload a photo.',
      );
    }
    if (bytes.isEmpty) {
      throw const ProfilePhotoException(
        'The selected image could not be read.',
      );
    }
    if (_cloudName.trim().isEmpty || _uploadPreset.trim().isEmpty) {
      throw const ProfilePhotoException(
        'Profile photo uploads are not configured. Set the Cloudinary cloud '
        'name and unsigned upload preset.',
      );
    }

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final request =
        http.MultipartRequest(
            'POST',
            Uri.https('api.cloudinary.com', '/v1_1/$_cloudName/image/upload'),
          )
          ..fields['upload_preset'] = _uploadPreset
          ..files.add(
            http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: 'avatar_${uid.trim()}_$stamp.jpg',
              contentType: MediaType.parse(contentType),
            ),
          );

    late http.Response response;
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      response = await http.Response.fromStream(streamed);
    } on ProfilePhotoException {
      rethrow;
    } catch (_) {
      throw const ProfilePhotoException(
        'The photo could not be uploaded. Check your connection and try again.',
      );
    }

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? message;
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          final value = error['message'];
          if (value is String && value.isNotEmpty) message = value;
        }
      }
      throw ProfilePhotoException(
        message ?? 'The photo could not be uploaded. Please try again.',
      );
    }

    final url = decoded is Map<String, dynamic> ? decoded['secure_url'] : null;
    if (url is! String || url.isEmpty) {
      throw const ProfilePhotoException(
        'The upload finished without an image link. Please try again.',
      );
    }
    return url;
  }
}
