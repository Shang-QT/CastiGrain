import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/main.dart';

const String _confirmation =
    'If an account exists for this email, a password reset link will be sent. '
    'Please check your inbox.';

void main() {
  Future<void> pumpLogin(
    WidgetTester tester, {
    required Future<void> Function(String email) sendPasswordResetEmail,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      CastiGrainApp(sendPasswordResetEmail: sendPasswordResetEmail),
    );
    await tester.pumpAndSettle();
  }

  Finder emailField() => find.byType(TextFormField).at(0);

  Future<void> tapForgotPassword(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Forgot Password?'));
    await tester.tap(find.text('Forgot Password?'));
    await tester.pump();
  }

  testWidgets('asks for an email when the field is empty', (tester) async {
    var calls = 0;
    await pumpLogin(tester, sendPasswordResetEmail: (_) async => calls++);

    await tapForgotPassword(tester);

    expect(find.text('Enter your email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsNothing);
    expect(calls, 0);
  });

  testWidgets('email warnings do not move the login fields or controls', (
    tester,
  ) async {
    await pumpLogin(tester, sendPasswordResetEmail: (_) async {});

    await tester.ensureVisible(find.text('Forgot Password?'));
    await tester.pumpAndSettle();

    List<Offset> formPositions() => [
      tester.getTopLeft(emailField()),
      tester.getTopLeft(find.byType(TextFormField).at(1)),
      tester.getTopLeft(find.text('Forgot Password?')),
      tester.getTopLeft(find.text('Log In')),
    ];

    final initialPositions = formPositions();

    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email address'), findsOneWidget);
    expect(formPositions(), initialPositions);

    await tester.enterText(emailField(), 'not-an-email');
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(formPositions(), initialPositions);
  });

  testWidgets('rejects an invalid email without validating the password', (
    tester,
  ) async {
    var calls = 0;
    await pumpLogin(tester, sendPasswordResetEmail: (_) async => calls++);

    await tester.enterText(emailField(), 'not-an-email');
    await tapForgotPassword(tester);

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsNothing);
    expect(calls, 0);
  });

  testWidgets('sends a trimmed email and shows the generic confirmation', (
    tester,
  ) async {
    String? sentEmail;
    await pumpLogin(
      tester,
      sendPasswordResetEmail: (email) async => sentEmail = email,
    );

    await tester.enterText(emailField(), '  owner@castigrain.com  ');
    await tapForgotPassword(tester);
    await tester.pumpAndSettle();

    expect(sentEmail, 'owner@castigrain.com');
    expect(find.text(_confirmation), findsOneWidget);
  });

  testWidgets('shows the same confirmation for user-not-found', (tester) async {
    await pumpLogin(
      tester,
      sendPasswordResetEmail: (_) async {
        throw FirebaseAuthException(code: 'user-not-found');
      },
    );

    await tester.enterText(emailField(), 'missing@example.com');
    await tapForgotPassword(tester);
    await tester.pumpAndSettle();

    expect(find.text(_confirmation), findsOneWidget);
    expect(find.textContaining('not found'), findsNothing);
    expect(find.textContaining('registered'), findsNothing);
  });

  testWidgets('shows an understandable message on a network error', (
    tester,
  ) async {
    await pumpLogin(
      tester,
      sendPasswordResetEmail: (_) async {
        throw FirebaseAuthException(code: 'network-request-failed');
      },
    );

    await tester.enterText(emailField(), 'owner@castigrain.com');
    await tapForgotPassword(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Network error. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.text(_confirmation), findsNothing);
    expect(find.text('Forgot Password?'), findsOneWidget);
  });

  testWidgets('asks the user to wait after too many reset requests', (
    tester,
  ) async {
    await pumpLogin(
      tester,
      sendPasswordResetEmail: (_) async {
        throw FirebaseAuthException(code: 'too-many-requests');
      },
    );

    await tester.enterText(emailField(), 'owner@castigrain.com');
    await tapForgotPassword(tester);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Too many reset requests. Please wait a moment before trying again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('handles unexpected failures gracefully', (tester) async {
    await pumpLogin(
      tester,
      sendPasswordResetEmail: (_) async => throw StateError('unexpected'),
    );

    await tester.enterText(emailField(), 'owner@castigrain.com');
    await tapForgotPassword(tester);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Unable to send a password reset link right now. Please try again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows Sending... and blocks repeated requests', (tester) async {
    final completer = Completer<void>();
    var calls = 0;
    await pumpLogin(
      tester,
      sendPasswordResetEmail: (_) {
        calls++;
        return completer.future;
      },
    );

    await tester.enterText(emailField(), 'owner@castigrain.com');
    await tapForgotPassword(tester);

    expect(find.text('Sending...'), findsOneWidget);
    expect(calls, 1);

    final button = find.ancestor(
      of: find.text('Sending...'),
      matching: find.byType(TextButton),
    );
    expect(tester.widget<TextButton>(button).onPressed, isNull);

    await tester.tap(find.text('Sending...'));
    await tester.pump();
    expect(calls, 1);

    completer.complete();
    await tester.pumpAndSettle();

    expect(find.text(_confirmation), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
  });

  testWidgets('works on a narrow mobile screen without overflow', (
    tester,
  ) async {
    await pumpLogin(
      tester,
      sendPasswordResetEmail: (_) async {},
      size: const Size(320, 568),
    );

    await tester.enterText(emailField(), 'owner@castigrain.com');
    await tapForgotPassword(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(_confirmation), findsOneWidget);
  });
}
