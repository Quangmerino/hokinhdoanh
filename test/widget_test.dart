import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ho_kinh_doanh/core/services/location_service.dart';
import 'package:ho_kinh_doanh/core/storage/token_storage.dart';
import 'package:ho_kinh_doanh/core/theme/app_theme.dart';
import 'package:ho_kinh_doanh/core/utils/validators.dart';
import 'package:ho_kinh_doanh/core/utils/vietqr_helper.dart';
import 'package:ho_kinh_doanh/core/widgets/modern_ui.dart';
import 'package:ho_kinh_doanh/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const HoKinhDoanhApp());
    await tester.pumpAndSettle();
    expect(find.byType(HoKinhDoanhApp), findsOneWidget);
    // Unauthenticated user should see LoginScreen
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
  });

  testWidgets('POS opens first and preserves the cart when changing layout', (
    tester,
  ) async {
    final ctrl = BusinessController();
    addTearDown(ctrl.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ctrl.products = [
      const ProductModel(
        id: 1,
        sku: 'TRA',
        name: 'Trà xanh',
        categoryId: 1,
        baseUnit: 'Chai',
        stockQty: 40,
        retailPrice: 12000,
        packUnitName: 'Thùng lớn',
        packRate: 24,
        packPrice: 260000,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: MainNavigationShell(controller: ctrl),
      ),
    );

    expect(find.byType(PosOrderScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Trà xanh'));
    await tester.pumpAndSettle();
    expect(ctrl.posCart.single.product.sku, 'TRA');

    await tester.tap(find.byTooltip('Tùy chỉnh thanh toán'));
    await tester.pumpAndSettle();
    expect(find.text('Thanh toán đơn bán').hitTestable(), findsOneWidget);

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Thanh toán đơn bán').hitTestable(), findsOneWidget);
    expect(ctrl.posCart.single.product.sku, 'TRA');
    expect(tester.takeException(), isNull);
  });

  test('StoreConfig themeMode serialization & defaults', () {
    const config = StoreConfig(storeName: 'Test Store');
    expect(config.themeMode, 'system');

    final map = config.toMap();
    expect(map['theme_mode'], 'system');

    final fromMap = StoreConfig.fromMap(map);
    expect(fromMap.themeMode, 'system');

    final darkConfig = config.copyWith(themeMode: 'dark');
    expect(darkConfig.themeMode, 'dark');
    expect(darkConfig.toMap()['theme_mode'], 'dark');
  });

  test('UserModel serialization and copyWith', () {
    const user = UserModel(
      id: 1,
      fullName: 'Nguyễn Văn A',
      phone: '0987654321',
      email: 'a@gmail.com',
      storeName: 'Tạp Hóa A',
      recoveryChannel: 'sms',
      createdAt: '2026-11-05',
    );

    final map = user.toMap();
    expect(map['full_name'], 'Nguyễn Văn A');
    expect(map['phone'], '0987654321');
    expect(map['email'], 'a@gmail.com');
    expect(map['recovery_channel'], 'sms');

    final fromMap = UserModel.fromMap(map);
    expect(fromMap.fullName, 'Nguyễn Văn A');
    expect(fromMap.email, 'a@gmail.com');

    final updated = user.copyWith(recoveryChannel: 'whatsapp');
    expect(updated.recoveryChannel, 'whatsapp');
  });

  test('Diacritic-insensitive Vietnamese search & VietQR bank resolution', () {
    expect(AppFormatters.matchesSearch('Gạo ST25 Đặc Biệt', 'gao st25'), isTrue);
    expect(AppFormatters.matchesSearch('Nước ngọt Coca Cola', 'nuoc ngot'), isTrue);
    expect(AppFormatters.matchesSearch('Đường cát trắng', 'duong cat'), isTrue);
    expect(AppFormatters.matchesSearch('Bia Hà Nội', 'pepsi'), isFalse);

    // Ensure Vietcombank & Techcombank do NOT mis-match MB Bank ('mb' substring)
    final vcb = VietQrHelper.resolveBank('Vietcombank');
    expect(vcb?.bin, '970436');
    final tcb = VietQrHelper.resolveBank('Techcombank');
    expect(tcb?.bin, '970407');
    final mb = VietQrHelper.resolveBank('MB Bank');
    expect(mb?.bin, '970422');

    // OrderRecordModel.canCancel requires non-cancelled status and line items
    const legacyOrder = OrderRecordModel(
      id: 1,
      dateStr: '2026-12-14 08:00',
      orderType: 'SALE',
      totalAmount: 100000,
      cogs: 80000,
      paidAmount: 100000,
      debtAmount: 0,
      description: 'Đơn cũ',
    );
    expect(legacyOrder.canCancel, isFalse);

    const itemizedOrder = OrderRecordModel(
      id: 2,
      dateStr: '2026-12-14 09:00',
      orderType: 'SALE',
      totalAmount: 100000,
      cogs: 80000,
      paidAmount: 100000,
      debtAmount: 0,
      description: 'Đơn mới',
      items: [
        OrderLineItem(
          productId: 1,
          productName: 'Gạo',
          quantity: 2,
          isPack: false,
          baseQty: 2,
          unitPrice: 50000,
          lineTotal: 100000,
        ),
      ],
    );
    expect(itemizedOrder.canCancel, isTrue);
  });

  test('Auth & Currency Validators', () {
    expect(Validators.requiredEmail(''), isNotNull);
    expect(Validators.requiredEmail('invalid-email'), isNotNull);
    expect(Validators.requiredEmail('test@gmail.com'), isNull);
    expect(Validators.requiredEmail('shop+1@mybusiness.store'), isNull);

    expect(Validators.phone('+84987654321'), isNull);
    expect(Validators.phone('0987654321'), isNull);
    expect(Validators.phone('12345'), isNotNull);

    expect(Validators.nonNegativeCurrency('-50000'), isNotNull);
    expect(Validators.nonNegativeCurrency('50.000'), isNull);

    expect(Validators.password('12345'), isNotNull);
    expect(Validators.password('123456'), isNull);

    expect(Validators.confirmPassword('123456', '654321'), isNotNull);
    expect(Validators.confirmPassword('123456', '123456'), isNull);
  });

  test('BusinessController logout clears all domain state', () async {
    final ctrl = BusinessController();
    ctrl.categories.add(const CategoryNode(id: 1, name: 'Test', icon: '📦', materializedPath: '/1/'));
    ctrl.suppliers.add(const SupplierModel(id: 1, name: 'NCC A'));
    ctrl.products.add(const ProductModel(id: 1, sku: 'SP1', name: 'SP 1', categoryId: 1, baseUnit: 'Cái', retailPrice: 10000));
    ctrl.selectedCategoryId = 1;
    ctrl.selectedSupplierId = 1;

    await ctrl.logout();

    expect(ctrl.isAuthenticated, isFalse);
    expect(ctrl.categories, isEmpty);
    expect(ctrl.suppliers, isEmpty);
    expect(ctrl.products, isEmpty);
    expect(ctrl.selectedCategoryId, isNull);
    expect(ctrl.selectedSupplierId, isNull);
  });

  test('BusinessController theme mode changes', () async {
    final ctrl = BusinessController();
    expect(ctrl.themeMode, ThemeMode.system);

    await ctrl.setThemeMode(ThemeMode.dark);
    expect(ctrl.themeMode, ThemeMode.dark);
    expect(ctrl.storeConfig.themeMode, 'dark');

    await ctrl.setThemeMode(ThemeMode.light);
    expect(ctrl.themeMode, ThemeMode.light);
    expect(ctrl.storeConfig.themeMode, 'light');

    await ctrl.setThemeMode(ThemeMode.system);
    expect(ctrl.themeMode, ThemeMode.system);
    expect(ctrl.storeConfig.themeMode, 'system');
  });

  test('Low stock (< 10) alerts and Vietnam region mapping', () {
    final ctrl = BusinessController();
    ctrl.products.addAll([
      const ProductModel(id: 1, sku: 'A', name: 'Hết hàng', categoryId: 1, baseUnit: 'Cái', stockQty: 0, retailPrice: 10000),
      const ProductModel(id: 2, sku: 'B', name: 'Còn 9', categoryId: 1, baseUnit: 'Cái', stockQty: 9, retailPrice: 10000),
      const ProductModel(id: 3, sku: 'C', name: 'Còn 10', categoryId: 1, baseUnit: 'Cái', stockQty: 10, retailPrice: 10000),
    ]);

    expect(ctrl.criticalLowStockProducts.length, 2);
    expect(ctrl.outOfStockCount, 1);
    expect(ctrl.totalAlertCount, 2);

    expect(LocationService.mapProvinceToRegion('Hà Nội'), 'NORTH');
    expect(LocationService.mapProvinceToRegion('Đà Nẵng'), 'CENTRAL');
    expect(LocationService.mapProvinceToRegion('Đắk Lắk'), 'HIGHLANDS');
    expect(LocationService.mapProvinceToRegion('TP. Hồ Chí Minh'), 'SOUTH');
  });

  test('Expiry date alerts, font scale, and owner/staff RBAC', () async {
    final ctrl = BusinessController();
    final yesterday = DateTime.now().subtract(const Duration(days: 1)).toIso8601String().substring(0, 10);
    final inTenDays = DateTime.now().add(const Duration(days: 10)).toIso8601String().substring(0, 10);
    final nextYear = DateTime.now().add(const Duration(days: 365)).toIso8601String().substring(0, 10);

    ctrl.products.addAll([
      ProductModel(id: 1, sku: 'E1', name: 'Quá hạn', categoryId: 1, baseUnit: 'Hộp', stockQty: 20, retailPrice: 10000, expiryDate: yesterday),
      ProductModel(id: 2, sku: 'E2', name: 'Sắp hết hạn', categoryId: 1, baseUnit: 'Hộp', stockQty: 20, retailPrice: 10000, expiryDate: inTenDays),
      ProductModel(id: 3, sku: 'E3', name: 'Còn xa', categoryId: 1, baseUnit: 'Hộp', stockQty: 20, retailPrice: 10000, expiryDate: nextYear),
    ]);

    expect(ctrl.expiringSoonProducts.length, 2);
    expect(ctrl.products[0].isExpired, isTrue);
    expect(ctrl.products[1].isExpiringSoon, isTrue);
    expect(ctrl.products[2].isExpiringSoon, isFalse);

    await ctrl.setFontScale(1.3);
    expect(ctrl.fontScale, 1.3);

    // Fail-closed: unauthenticated user is not owner
    expect(ctrl.isOwner, isFalse);

    ctrl.currentUser = const UserModel(
      id: 2,
      fullName: 'Nhân viên A',
      phone: '0911111111',
      email: 'nv@test.com',
      storeName: 'Tiệm A',
      role: 'STAFF',
      ownerId: 1,
      createdAt: '2026-12-10',
    );
    expect(ctrl.isOwner, isFalse);

    ctrl.currentUser = const UserModel(
      id: 1,
      fullName: 'Chủ Hộ',
      phone: '0900000000',
      email: 'owner@test.com',
      storeName: 'Tiệm A',
      role: 'OWNER',
      createdAt: '2026-12-10',
    );
    expect(ctrl.isOwner, isTrue);
  });

  test('TokenStorage persists token, cached user, store config, and last identifier', () async {
    final storage = TokenStorage();
    const user = UserModel(
      id: 7,
      fullName: 'Chủ Cửa Hàng',
      phone: '0901234567',
      email: 'chu@shop.vn',
      storeName: 'Tạp Hóa Minh Quang',
      role: 'OWNER',
      createdAt: '2026-12-12',
    );
    const store = StoreConfig(
      storeName: 'Tạp Hóa Minh Quang',
      bankName: 'Vietcombank',
      bankAccount: '0123456789',
    );

    await storage.saveToken('jwt-token-123');
    await storage.saveUser(user);
    await storage.saveStoreConfig(store);
    await storage.saveLastIdentifier('0901234567');

    expect(await storage.getToken(), 'jwt-token-123');
    final restoredUser = await storage.getUser();
    expect(restoredUser, isNotNull);
    expect(restoredUser!.fullName, 'Chủ Cửa Hàng');
    expect(restoredUser.phone, '0901234567');

    final restoredStore = await storage.getStoreConfig();
    expect(restoredStore, isNotNull);
    expect(restoredStore!.storeName, 'Tạp Hóa Minh Quang');
    expect(await storage.getLastIdentifier(), '0901234567');
  });

  testWidgets('App restores persisted session immediately without showing LoginScreen', (
    tester,
  ) async {
    const cachedUser = UserModel(
      id: 10,
      fullName: 'Nguyễn Minh Quang',
      phone: '0988888888',
      email: 'quang@shop.vn',
      storeName: 'Cửa Hàng Quang',
      createdAt: '2026-12-12',
    );
    SharedPreferences.setMockInitialValues({
      'hkd_access_token': 'persisted-valid-token',
      'hkd_cached_user': jsonEncode(cachedUser.toMap()),
      'hkd_cached_store_config': jsonEncode(
        const StoreConfig(storeName: 'Cửa Hàng Quang').toMap(),
      ),
    });

    await tester.pumpWidget(const HoKinhDoanhApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MainNavigationShell), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('Cửa Hàng Quang'), findsOneWidget);
  });

  testWidgets('Responsive inner screens render cleanly with uniform KPI heights on mobile and desktop', (
    tester,
  ) async {
    final ctrl = BusinessController();
    addTearDown(ctrl.dispose);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ctrl.categories = [
      const CategoryNode(id: 1, name: 'Đồ uống', icon: '🥤', materializedPath: '/1/'),
    ];
    ctrl.products = [
      const ProductModel(id: 1, sku: 'SP1', name: 'Nước suối', categoryId: 1, baseUnit: 'Chai', stockQty: 5, retailPrice: 5000),
      const ProductModel(id: 2, sku: 'SP2', name: 'Trà xanh', categoryId: 1, baseUnit: 'Chai', stockQty: 25, retailPrice: 10000),
    ];
    ctrl.households = [
      const HouseholdModel(id: 1, name: 'Hộ Anh Nam', headName: 'Anh Nam', phone: '0901111222', currentDebt: 150000, containerOwed: 2),
    ];

    for (final size in const [Size(375, 812), Size(1440, 900)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: Scaffold(body: ReportsCashflowScreen(controller: ctrl)),
        ),
      );
      await tester.pumpAndSettle();

      final kpiFinder = find.byType(ModernKpiCard);
      expect(kpiFinder, findsAtLeastNWidgets(4));
      final firstSize = tester.getSize(kpiFinder.at(0));
      final secondSize = tester.getSize(kpiFinder.at(1));
      expect(firstSize.width, closeTo(secondSize.width, 0.5));
      expect(firstSize.height, closeTo(secondSize.height, 0.5));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: Scaffold(body: HouseholdDebtScreen(controller: ctrl)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ResponsiveTwoPane), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: Scaffold(body: CatalogScreen(controller: ctrl, onSwitchToPos: () {})),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ResponsiveTwoPane), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  test('VietQrHelper builds valid EMVCo NAPAS 247 payload with CRC-16 and clean QuickLink', () {
    final payload = VietQrHelper.buildEmvCoPayload(
      bankName: 'MB Bank',
      accountNumber: '0987 654 321',
      amount: 150000,
      addInfo: 'Thanh toán công nợ Hộ Anh Năm (Thôn 2)',
    );

    expect(payload, isNotNull);
    expect(payload!, startsWith('000201010212'));
    expect(payload, contains('A000000727'));
    expect(payload, contains('970422'));
    expect(payload, contains('0987654321'));
    expect(payload, contains('QRIBFTTA'));
    expect(payload, contains('5303704'));
    expect(payload, contains('5406150000'));
    expect(payload, contains('5802VN'));
    expect(payload, contains('Thanh toan cong no Ho Anh Nam Thon 2'));

    // Verify CRC-16/CCITT-FALSE matches last 4 hex chars
    final withoutCrc = payload.substring(0, payload.length - 4);
    final actualCrc = payload.substring(payload.length - 4);
    expect(actualCrc, VietQrHelper.crc16Ccitt(withoutCrc));

    final link = VietQrHelper.buildQuickLinkUrl(
      bankName: 'Vietcombank',
      accountNumber: '0011 2233 44',
      amount: 200000,
      addInfo: 'Trả nợ chị Hồng',
      accountName: 'Nguyễn Minh Quang',
    );
    expect(link, isNotNull);
    expect(link!, startsWith('https://img.vietqr.io/image/970436-0011223344-compact2.png?'));
    expect(link, contains('addInfo=Tra%20no%20chi%20Hong'));
    expect(link, contains('accountName=NGUYEN%20MINH%20QUANG'));
    expect(link, isNot(contains('+')));
  });

  testWidgets('6AM morning report & offline sync banners work and navigate to Reports', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'hkd_pending_sync_queue': jsonEncode([
        {
          'id': 'offline-1',
          'userKey': '1',
          'type': 'ORDER_CHECKOUT',
          'summary': 'Đơn bán (120.000đ)',
          'payload': <String, dynamic>{},
        },
      ]),
    });
    final ctrl = BusinessController();
    addTearDown(ctrl.dispose);
    await ctrl.init();

    // 5:30 AM -> morning report not ready yet
    ctrl.nowProvider = () => DateTime(2026, 12, 14, 5, 30);
    ctrl.currentUser = const UserModel(
      id: 1,
      fullName: 'Chủ Shop',
      phone: '0901234567',
      email: 'shop@test.vn',
      storeName: 'Tiệm A',
      createdAt: '2026-12-01',
    );
    expect(ctrl.isMorningReportReady, isFalse);
    expect(ctrl.hasUnreadMorningReport, isFalse);

    // 6:15 AM -> morning report ready for yesterday (2026-12-13)
    ctrl.nowProvider = () => DateTime(2026, 12, 14, 6, 15);
    ctrl.orders = [
      const OrderRecordModel(
        id: 101,
        dateStr: '2026-12-13 10:00',
        orderType: 'SALE',
        totalAmount: 500000,
        cogs: 350000,
        paidAmount: 400000,
        debtAmount: 100000,
        description: 'Bán gạo',
      ),
    ];
    ctrl.cashTransactions = [
      const CashTxModel(
        id: 201,
        dateStr: '2026-12-13 18:00',
        flow: 'OUT',
        category: 'OPERATING_EXPENSE',
        method: 'CASH',
        amount: 50000,
        note: 'Tiền điện',
      ),
    ];

    expect(ctrl.isMorningReportReady, isTrue);
    expect(ctrl.hasUnreadMorningReport, isTrue);
    expect(ctrl.pendingSyncCount, 1);
    final summary = ctrl.yesterdayMorningReport;
    expect(summary.totalRevenue, 500000);
    expect(summary.grossProfit, 150000);
    expect(summary.netProfit, 100000);
    expect(summary.newDebtAmount, 100000);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: MainNavigationShell(controller: ctrl),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('bản ghi chưa đồng bộ'), findsOneWidget);
    expect(find.text('Đồng bộ ngay'), findsOneWidget);
    expect(find.text('Xem báo cáo'), findsOneWidget);

    await tester.tap(find.text('Xem báo cáo'));
    await tester.pumpAndSettle();

    expect(find.byType(ReportsCashflowScreen), findsOneWidget);
    expect(ctrl.hasUnreadMorningReport, isFalse);
    expect(ctrl.reportGranularity, 'DAY');
    expect(ctrl.reportAnchorDate, '2026-12-13');
  });

  testWidgets('Supplier cards keep ample text width without vertical text squishing', (
    tester,
  ) async {
    final ctrl = BusinessController();
    addTearDown(ctrl.dispose);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ctrl.currentUser = const UserModel(
      id: 1,
      fullName: 'Chủ Hộ',
      phone: '0901234567',
      email: 'owner@shop.vn',
      storeName: 'Tạp Hóa A',
      role: 'OWNER',
      createdAt: '2026-12-01',
    );
    ctrl.categories = [
      const CategoryNode(id: 1, name: 'Đồ uống', icon: '🥤', materializedPath: '/1/'),
    ];
    ctrl.suppliers = [
      const SupplierModel(
        id: 1,
        name: 'Công Ty Phân Phối Bia Nước Ngọt Miền Bắc',
        phone: '0987654321',
        payableDebt: 15500000,
        categoryIds: [1],
      ),
    ];

    for (final size in const [Size(320, 760), Size(1024, 900)]) {
      tester.view.physicalSize = size;
      for (final mode in const ['category', 'supplier']) {
        ctrl.treeMode = mode;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(Brightness.light),
            home: Scaffold(
              body: CatalogScreen(controller: ctrl, onSwitchToPos: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final nameFinder = find.text('Công Ty Phân Phối Bia Nước Ngọt Miền Bắc');
        await tester.scrollUntilVisible(
          nameFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(nameFinder, findsOneWidget);
        final textBox = tester.getSize(nameFinder);
        // Supplier name must have generous horizontal width (>= 140px), never squished to a narrow vertical column
        expect(textBox.width, greaterThanOrEqualTo(140));
        expect(textBox.height, lessThan(60));
        expect(tester.takeException(), isNull);
      }
    }
  });
}
