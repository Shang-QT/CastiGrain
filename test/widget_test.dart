import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/main.dart';

import 'support/fake_inventory_repository.dart';

void main() {
  Future<void> pumpLogin(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Future<void> Function(String email, String password)?
    signInWithEmailAndPassword,
    Future<void> Function(String email)? sendPasswordResetEmail,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      CastiGrainApp(
        signInWithEmailAndPassword: signInWithEmailAndPassword,
        sendPasswordResetEmail: sendPasswordResetEmail,
        inventoryRepository: FakeInventoryRepository.seeded(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the CastiGrain login screen', (tester) async {
    await pumpLogin(tester);

    expect(find.text('Casti'), findsOneWidget);
    expect(find.text('Grain'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('toggles password visibility', (tester) async {
    await pumpLogin(tester);

    TextField passwordField() {
      return tester.widget<TextField>(
        find.descendant(
          of: find.byType(TextFormField).at(1),
          matching: find.byType(TextField),
        ),
      );
    }

    expect(passwordField().obscureText, isTrue);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pump();

    expect(passwordField().obscureText, isFalse);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
  });

  testWidgets('validates empty credentials', (tester) async {
    await pumpLogin(tester);

    await tester.tap(find.text('Log In'));
    await tester.pump();

    expect(find.text('Enter your email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('signs in with valid credentials', (tester) async {
    final signIn = Completer<void>();
    await pumpLogin(
      tester,
      signInWithEmailAndPassword: (_, _) => signIn.future,
    );

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'owner@castigrain.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Log In'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    signIn.complete();
    await tester.pumpAndSettle();

    expect(find.text('Good Day, Admin!'), findsOneWidget);
  });

  testWidgets('navigates between dashboard and inventory', (tester) async {
    await pumpLogin(tester, signInWithEmailAndPassword: (_, _) async {});

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'owner@castigrain.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Good Day, Admin!'), findsOneWidget);

    await tester.tap(find.text('Inventory').first);
    await tester.pumpAndSettle();

    expect(find.text('Inventory'), findsWidgets);
    expect(find.text('Dinorado Rice'), findsOneWidget);

    await tester.tap(find.text('Dashboard').first);
    await tester.pumpAndSettle();

    expect(find.text('Good Day, Admin!'), findsOneWidget);
  });

  testWidgets('scrolls without overflow on a compact screen', (tester) async {
    await pumpLogin(tester, size: const Size(320, 568));

    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Log In'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log In'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Enter your email address'), findsOneWidget);
  });
}
