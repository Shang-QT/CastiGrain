// Temporary check: validation errors must not shift the form layout.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/login_screen.dart';
import 'package:castigrain/screens/register_screen.dart';
import 'package:castigrain/theme/app_theme.dart';

void main() {
  testWidgets('login and register use a plain navy background', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    for (final screen in [const LoginScreen(), const RegisterScreen()]) {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        AppColors.canvas,
      );
      expect(find.byType(CustomScrollView), findsOneWidget);
    }
  });

  testWidgets('login fields stay put when errors appear', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
    );
    await tester.pumpAndSettle();

    final passwordBefore = tester.getTopLeft(find.byType(TextFormField).at(1));
    final buttonBefore = tester.getTopLeft(find.text('Log In'));

    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    final passwordAfter = tester.getTopLeft(find.byType(TextFormField).at(1));
    final buttonAfter = tester.getTopLeft(find.text('Log In'));

    expect(passwordAfter, passwordBefore);
    expect(buttonAfter, buttonBefore);
  });

  testWidgets('register fields stay put when errors appear', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const RegisterScreen()),
    );
    await tester.pumpAndSettle();

    final positionsBefore = [
      for (var i = 0; i < 4; i++)
        tester.getTopLeft(find.byType(TextFormField).at(i)),
    ];
    final buttonBefore = tester.getTopLeft(find.text('Create Account'));

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    final positionsAfter = [
      for (var i = 0; i < 4; i++)
        tester.getTopLeft(find.byType(TextFormField).at(i)),
    ];
    final buttonAfter = tester.getTopLeft(find.text('Create Account'));

    expect(positionsAfter, positionsBefore);
    expect(buttonAfter, buttonBefore);
  });
}
