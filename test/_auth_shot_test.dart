// Temporary visual check for auth error spacing.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/login_screen.dart';
import 'package:castigrain/screens/register_screen.dart';
import 'package:castigrain/theme/app_theme.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Future<void> _loadAppFonts() async {
  await _loadFont('Roboto', [
    r'C:\flutter\bin\cache\artifacts\material_fonts\roboto-regular.ttf',
    r'C:\flutter\bin\cache\artifacts\material_fonts\roboto-medium.ttf',
    r'C:\flutter\bin\cache\artifacts\material_fonts\roboto-bold.ttf',
    r'C:\flutter\bin\cache\artifacts\material_fonts\roboto-black.ttf',
  ]);
  await _loadFont('MaterialIcons', [
    r'C:\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
  ]);
}

Future<void> _capture(
  WidgetTester tester,
  Widget screen,
  String name,
  String submitLabel,
) async {
  await _loadAppFonts();
  debugDefaultTargetPlatformOverride = TargetPlatform.android;

  debugDisableShadows = false;
  try {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: screen,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(submitLabel));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  } finally {
    debugDisableShadows = true;
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  testWidgets('capture auth login errors', (tester) async {
    await _capture(tester, const LoginScreen(), 'auth_login_errors', 'Log In');
  });

  testWidgets('capture auth register errors', (tester) async {
    await _capture(
      tester,
      const RegisterScreen(),
      'auth_register_errors',
      'Create Account',
    );
  });
}
