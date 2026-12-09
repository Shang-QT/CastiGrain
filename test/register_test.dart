import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/main.dart';
import 'package:castigrain/screens/register_screen.dart';
import 'package:castigrain/theme/app_theme.dart';

Future<bool> _createAccountStub({
  required String fullName,
  required String email,
  required String password,
}) async {
  return true;
}

void main() {
  Future<void> pumpRegister(
    WidgetTester tester, {
    CustomerAccountCreator? createCustomerAccount,
    Size size = const Size(390, 1000),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RegisterScreen(
          createCustomerAccount: createCustomerAccount ?? _createAccountStub,
        ),
        routes: {'/login': (_) => const Scaffold(body: Text('Login route'))},
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder fieldAt(int index) => find.byType(TextFormField).at(index);

  Future<void> fillValidForm(
    WidgetTester tester, {
    String name = 'Admin User',
    String email = 'admin@castigrain.com',
    String password = 'secret123',
    String? confirmPassword,
  }) async {
    await tester.enterText(fieldAt(0), name);
    await tester.enterText(fieldAt(1), email);
    await tester.enterText(fieldAt(2), password);
    await tester.enterText(fieldAt(3), confirmPassword ?? password);
  }

  Finder createAccountButton() =>
      find.widgetWithText(FilledButton, 'Create Account');

  Future<void> tapCreateAccount(WidgetTester tester) async {
    await tester.ensureVisible(createAccountButton());
    await tester.tap(createAccountButton());
    await tester.pump();
  }

  testWidgets('validates all empty fields after submission', (tester) async {
    var calls = 0;
    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            calls++;
            return true;
          },
    );

    await tapCreateAccount(tester);

    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.text('Enter your email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(find.text('Confirm your password'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('rejects an invalid email address', (tester) async {
    var calls = 0;
    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            calls++;
            return true;
          },
    );

    await fillValidForm(tester, email: 'not-an-email');
    await tapCreateAccount(tester);

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('rejects a password shorter than six characters', (tester) async {
    var calls = 0;
    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            calls++;
            return true;
          },
    );

    await fillValidForm(tester, password: '12345');
    await tapCreateAccount(tester);

    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('rejects mismatched passwords', (tester) async {
    var calls = 0;
    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            calls++;
            return true;
          },
    );

    await fillValidForm(
      tester,
      password: 'secret123',
      confirmPassword: 'secret124',
    );
    await tapCreateAccount(tester);

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('creates an account without a special build flag', (
    tester,
  ) async {
    String? capturedName;
    String? capturedEmail;
    String? capturedPassword;

    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            capturedName = fullName;
            capturedEmail = email;
            capturedPassword = password;
            return true;
          },
    );

    await fillValidForm(
      tester,
      name: '  Admin User  ',
      email: '  admin@castigrain.com  ',
    );
    await tapCreateAccount(tester);
    await tester.pumpAndSettle();

    expect(capturedName, 'Admin User');
    expect(capturedEmail, 'admin@castigrain.com');
    expect(capturedPassword, 'secret123');
    expect(find.text('Account created'), findsOneWidget);
    expect(find.textContaining('Your account is ready'), findsOneWidget);
    expect(find.textContaining('Admin-only setup'), findsNothing);
    expect(find.textContaining('authorized administrator'), findsNothing);

    await tester.tap(find.text('Go to Login'));
    await tester.pumpAndSettle();
    expect(find.text('Login route'), findsOneWidget);
  });

  testWidgets('shows an inline error when the email is already in use', (
    tester,
  ) async {
    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            throw FirebaseAuthException(code: 'email-already-in-use');
          },
    );

    await fillValidForm(tester);
    await tapCreateAccount(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('An account already exists for this email address.'),
      findsOneWidget,
    );
    expect(find.text('Account created'), findsNothing);
  });

  testWidgets('shows a network error and resets the loading state', (
    tester,
  ) async {
    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            throw FirebaseAuthException(code: 'network-request-failed');
          },
    );

    await fillValidForm(tester);
    await tapCreateAccount(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Network error. Check your connection and try again.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(createAccountButton());
    expect(button.onPressed, isNotNull);
  });

  testWidgets('asks the user to wait after too many attempts', (tester) async {
    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) async {
            throw FirebaseAuthException(code: 'too-many-requests');
          },
    );

    await fillValidForm(tester);
    await tapCreateAccount(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Too many attempts. Please wait a moment and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('shows Creating account... and blocks repeated submissions', (
    tester,
  ) async {
    final completer = Completer<bool>();
    var calls = 0;

    await pumpRegister(
      tester,
      createCustomerAccount:
          ({
            required String fullName,
            required String email,
            required String password,
          }) {
            calls++;
            return completer.future;
          },
    );

    await fillValidForm(tester);
    await tapCreateAccount(tester);

    expect(find.text('Creating account...'), findsOneWidget);
    expect(calls, 1);

    final button = find.ancestor(
      of: find.text('Creating account...'),
      matching: find.byType(FilledButton),
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.tap(find.text('Creating account...'));
    await tester.pump();
    expect(calls, 1);

    completer.complete(true);
    await tester.pumpAndSettle();

    expect(find.text('Account created'), findsOneWidget);
    await tester.tap(find.text('Go to Login'));
    await tester.pumpAndSettle();
    expect(find.text('Login route'), findsOneWidget);
  });

  testWidgets('registers through the app without a special build flag', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    String? capturedEmail;

    await tester.pumpWidget(
      CastiGrainApp(
        createCustomerAccount:
            ({
              required String fullName,
              required String email,
              required String password,
            }) async {
              capturedEmail = email;
              return true;
            },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Admin-only setup'), findsNothing);
    expect(find.textContaining('authorized administrator'), findsNothing);

    await fillValidForm(tester, email: 'new.user@castigrain.com');
    await tapCreateAccount(tester);
    await tester.pumpAndSettle();

    expect(capturedEmail, 'new.user@castigrain.com');
    expect(find.text('Account created'), findsOneWidget);
  });

  testWidgets(
    'reports a display-name update failure without losing the account',
    (tester) async {
      await pumpRegister(
        tester,
        createCustomerAccount:
            ({
              required String fullName,
              required String email,
              required String password,
            }) async {
              return false;
            },
      );

      await fillValidForm(tester);
      await tapCreateAccount(tester);
      await tester.pumpAndSettle();

      expect(find.text('Account created'), findsOneWidget);
      expect(
        find.textContaining('display name could not be saved'),
        findsOneWidget,
      );
    },
  );

  testWidgets('navigates between login and register', (tester) async {
    tester.view.physicalSize = const Size(390, 1000) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      CastiGrainApp(createCustomerAccount: _createAccountStub),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Create your account to get started.'), findsOneWidget);

    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Login'), findsOneWidget);
  });

  testWidgets(
    'scrolls to the create action on a compact screen with keyboard',
    (tester) async {
      await pumpRegister(tester, size: const Size(320, 568));

      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      await fillValidForm(tester);
      await tester.ensureVisible(createAccountButton());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.tap(createAccountButton());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Account created'), findsOneWidget);
    },
  );
}
