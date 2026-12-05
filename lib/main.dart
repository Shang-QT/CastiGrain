import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/register_screen.dart';
import 'services/inventory_repository.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase on Android only.
  // Chrome remains available for UI previews.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  runApp(const CastiGrainApp());
}

class CastiGrainApp extends StatelessWidget {
  const CastiGrainApp({
    super.key,
    this.signInWithEmailAndPassword,
    this.sendPasswordResetEmail,
    this.createAdminAccount,
    this.inventoryRepository,
  });

  /// Optional overrides used by widget tests. When omitted, authentication
  /// uses Firebase Authentication and inventory uses Firestore.
  final EmailPasswordSignIn? signInWithEmailAndPassword;
  final PasswordResetEmailSender? sendPasswordResetEmail;
  final AdminAccountCreator? createAdminAccount;
  final InventoryRepository? inventoryRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CastiGrain',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: LoginScreen(
        signInWithEmailAndPassword: signInWithEmailAndPassword,
        sendPasswordResetEmail: sendPasswordResetEmail,
      ),
      routes: {
        '/login': (_) => LoginScreen(
          signInWithEmailAndPassword: signInWithEmailAndPassword,
          sendPasswordResetEmail: sendPasswordResetEmail,
        ),
        '/register': (_) =>
            RegisterScreen(createAdminAccount: createAdminAccount),
        '/dashboard': (_) =>
            MainShell(inventoryRepository: inventoryRepository),
      },
    );
  }
}
