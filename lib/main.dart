import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'models/app_user.dart';
import 'screens/customer/customer_shell.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/register_screen.dart';
import 'services/account_security_service.dart';
import 'services/business_info_repository.dart';
import 'services/customer_order_repository.dart';
import 'services/dashboard_repository.dart';
import 'services/firestore_customer_order_repository.dart';
import 'services/firestore_inventory_repository.dart';
import 'services/firestore_user_repository.dart';
import 'services/inventory_repository.dart';
import 'services/purchase_repository.dart';
import 'services/sales_repository.dart';
import 'services/supplier_repository.dart';
import 'services/user_repository.dart';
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
    this.loadSignedInProfile,
    this.createCustomerAccount,
    this.inventoryRepository,
    this.salesRepository,
    this.customerOrderRepository,
    this.dashboardRepository,
    this.purchaseRepository,
    this.supplierRepository,
    this.userRepository,
    this.businessInfoRepository,
    this.accountSecurityService,
  });

  /// Optional overrides used by widget tests. When omitted, authentication
  /// uses Firebase Authentication and inventory uses Firestore.
  final EmailPasswordSignIn? signInWithEmailAndPassword;
  final PasswordResetEmailSender? sendPasswordResetEmail;
  final SignedInProfileLoader? loadSignedInProfile;
  final CustomerAccountCreator? createCustomerAccount;
  final InventoryRepository? inventoryRepository;
  final SalesRepository? salesRepository;
  final CustomerOrderRepository? customerOrderRepository;
  final DashboardRepository? dashboardRepository;
  final PurchaseRepository? purchaseRepository;
  final SupplierRepository? supplierRepository;
  final UserRepository? userRepository;
  final BusinessInfoRepository? businessInfoRepository;
  final AccountSecurityService? accountSecurityService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CastiGrain',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: LoginScreen(
        signInWithEmailAndPassword: signInWithEmailAndPassword,
        sendPasswordResetEmail: sendPasswordResetEmail,
        loadSignedInProfile: loadSignedInProfile,
      ),
      routes: {
        '/login': (_) => LoginScreen(
          signInWithEmailAndPassword: signInWithEmailAndPassword,
          sendPasswordResetEmail: sendPasswordResetEmail,
          loadSignedInProfile: loadSignedInProfile,
        ),
        '/register': (_) => RegisterScreen(
          createCustomerAccount: createCustomerAccount,
          userRepository: userRepository,
        ),
        '/dashboard': (context) {
          final arguments = ModalRoute.of(context)?.settings.arguments;
          return MainShell(
            user: arguments is AppUser ? arguments : null,
            inventoryRepository: inventoryRepository,
            salesRepository: salesRepository,
            customerOrderRepository: customerOrderRepository,
            dashboardRepository: dashboardRepository,
            purchaseRepository: purchaseRepository,
            supplierRepository: supplierRepository,
            userRepository: userRepository,
            businessInfoRepository: businessInfoRepository,
            accountSecurityService: accountSecurityService,
          );
        },
        '/customer': (context) {
          final arguments = ModalRoute.of(context)?.settings.arguments;
          if (arguments is! AppUser) {
            return LoginScreen(
              signInWithEmailAndPassword: signInWithEmailAndPassword,
              sendPasswordResetEmail: sendPasswordResetEmail,
              loadSignedInProfile: loadSignedInProfile,
            );
          }
          return CustomerShell(
            user: arguments,
            inventoryRepository:
                inventoryRepository ?? FirestoreInventoryRepository(),
            customerOrderRepository:
                customerOrderRepository ?? FirestoreCustomerOrderRepository(),
            userRepository: userRepository ?? FirestoreUserRepository(),
          );
        },
      },
    );
  }
}
