// Temporary visual check: renders all four shell tabs with real fonts.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_dashboard_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_purchase_repository.dart';
import 'support/fake_sales_repository.dart';
import 'support/fake_supplier_repository.dart';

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
  int index,
  String name, {
  double height = 1000,
}) async {
  await _loadAppFonts();

  debugDisableShadows = false;
  try {
    tester.view.physicalSize = Size(1170, height * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final inventory = FakeInventoryRepository.seeded();
    final suppliers = FakeSupplierRepository.seeded();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainShell(
          initialIndex: index,
          inventoryRepository: inventory,
          dashboardRepository: FakeDashboardRepository(),
          salesRepository: FakeSalesRepository(),
          customerOrderRepository: FakeCustomerOrderRepository(),
          purchaseRepository: FakePurchaseRepository(
            inventory: inventory,
            suppliers: suppliers,
          ),
          supplierRepository: suppliers,
          now: DateTime(2026, 12, 8),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MainShell),
      matchesGoldenFile('goldens/$name.png'),
    );
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  testWidgets('capture dashboard', (tester) async {
    await _capture(tester, 0, 'dashboard_screen', height: 1040);
  });

  testWidgets('capture inventory', (tester) async {
    await _capture(tester, 1, 'inventory_screen');
  });

  testWidgets('capture transactions', (tester) async {
    await _capture(tester, 2, 'transactions_screen');
  });

  testWidgets('capture purchases', (tester) async {
    await _capture(tester, 3, 'purchases_screen');
  });
}
