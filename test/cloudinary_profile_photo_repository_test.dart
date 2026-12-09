import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:castigrain/services/profile_photo_repository.dart';

void main() {
  final bytes = Uint8List.fromList([1, 2, 3, 4]);

  test('uploads to Cloudinary with the unsigned preset', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({'secure_url': 'https://res.cloudinary.com/demo/a.jpg'}),
        200,
      );
    });
    final repository = CloudinaryProfilePhotoRepository(
      client: client,
      cloudName: 'qcelhqpe',
      uploadPreset: 'castigrain',
    );

    final url = await repository.uploadProfilePhoto(
      uid: 'customer-uid',
      bytes: bytes,
    );

    expect(url, 'https://res.cloudinary.com/demo/a.jpg');
    expect(captured.method, 'POST');
    expect(captured.url.host, 'api.cloudinary.com');
    expect(captured.url.path, '/v1_1/qcelhqpe/image/upload');
    expect(captured.body, contains('castigrain'));
    expect(captured.body, contains('customer-uid'));
  });

  test('surfaces a Cloudinary rejection message', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'error': {'message': 'Upload preset must be unsigned'},
        }),
        400,
      ),
    );
    final repository = CloudinaryProfilePhotoRepository(
      client: client,
      cloudName: 'qcelhqpe',
      uploadPreset: 'castigrain',
    );

    await expectLater(
      repository.uploadProfilePhoto(uid: 'customer-uid', bytes: bytes),
      throwsA(
        isA<ProfilePhotoException>().having(
          (error) => error.message,
          'message',
          'Upload preset must be unsigned',
        ),
      ),
    );
  });

  test('refuses to upload without a configured preset', () async {
    final repository = CloudinaryProfilePhotoRepository(
      client: MockClient((_) async => http.Response('{}', 200)),
      cloudName: 'qcelhqpe',
      uploadPreset: '',
    );

    await expectLater(
      repository.uploadProfilePhoto(uid: 'customer-uid', bytes: bytes),
      throwsA(isA<ProfilePhotoException>()),
    );
  });

  test('refuses an empty image', () async {
    final repository = CloudinaryProfilePhotoRepository(
      client: MockClient((_) async => http.Response('{}', 200)),
    );

    await expectLater(
      repository.uploadProfilePhoto(uid: 'customer-uid', bytes: Uint8List(0)),
      throwsA(isA<ProfilePhotoException>()),
    );
  });
}
