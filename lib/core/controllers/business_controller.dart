import 'dart:math';
import 'package:flutter/material.dart';
import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../api/auth_api_service.dart';
import '../api/catalog_api_service.dart';
import '../api/product_api_service.dart';
import '../api/household_api_service.dart';
import '../api/order_api_service.dart';
import '../api/cashflow_api_service.dart';
import '../api/settings_api_service.dart';
import '../api/market_price_api_service.dart';
import '../models/models.dart';
import '../services/location_service.dart';
import '../storage/token_storage.dart';
import '../utils/formatters.dart';

/// Kết quả đồng bộ hàng đợi offline
typedef SyncResult = ({int synced, int failed, String? error});

class BusinessController extends ChangeNotifier {
  final TokenStorage _tokenStorage;
  final ApiClient apiClient;
  late final AuthApiService authApi = AuthApiService(apiClient: apiClient);
  late final CatalogApiService catalogApi = CatalogApiService(apiClient: apiClient);
  late final ProductApiService productApi = ProductApiService(apiClient: apiClient);
  late final HouseholdApiService householdApi = HouseholdApiService(apiClient: apiClient);
  late final OrderApiService orderApi = OrderApiService(apiClient: apiClient);
  late final CashflowApiService cashflowApi = CashflowApiService(apiClient: apiClient);
  late final SettingsApiService settingsApi = SettingsApiService(apiClient: apiClient);
  late final MarketPriceApiService marketPriceApi = MarketPriceApiService(apiClient: apiClient);
  final LocationService locationService = LocationService();

  /// Ngưỡng cảnh báo tồn kho thấp (dùng chung với ProductModel)
  static const double lowStockAlertThreshold = ProductModel.lowStockThreshold;

  BusinessController({ApiClient? client, TokenStorage? storage})
      : apiClient = client ?? ApiClient(),
        _tokenStorage = storage ?? TokenStorage() {
    apiClient.onUnauthorized = _handleUnauthorized;
  }

  UserModel? currentUser;
  bool get isAuthenticated => currentUser != null;

  /// Chỉ Chủ hộ mới có quyền quản trị. Mặc định đóng khi chưa có phiên.
  bool get isOwner => currentUser?.isOwner ?? false;

  double fontScale = 1.0; // 1.0 (Thường), 1.15 (Lớn), 1.30 (Rất lớn)
  List<UserModel> staffAccounts = [];

  StoreConfig storeConfig = const StoreConfig();
  List<CategoryNode> categories = [];
  List<SupplierModel> suppliers = [];
  List<ProductModel> products = [];
  List<HouseholdModel> households = [];
  List<OrderRecordModel> orders = [];
  List<CashTxModel> cashTransactions = [];

  int? _serverFundBalance;
  bool isRefreshing = false;
  bool _isLoggingOut = false;
  String? sessionNotice;
  String? lastLoginIdentifier;
  bool rememberMePreference = true;

  /// Đơn vừa chốt thành công (để mở nhanh hóa đơn / VietQR)
  OrderRecordModel? lastCompletedOrder;

  // Hàng đợi offline: lưu bền theo từng tài khoản, mỗi đơn có clientUuid chống ghi trùng
  List<Map<String, dynamic>> _allPendingItems = [];
  bool isSyncingPending = false;
  String? lastOfflineQueuedNotice;

  // Báo cáo tổng kết ngày hôm trước (mỗi 6h sáng)
  String? lastReadMorningReportDate;
  DateTime Function() nowProvider = DateTime.now;

  // UI & Filter State
  String treeMode = 'category'; // 'category' or 'supplier'
  int? selectedCategoryId;
  int? selectedSupplierId;
  final Set<String> expandedNodeKeys = {};

  // POS State
  String posOrderType = 'SALE'; // 'SALE' or 'PURCHASE'
  int? posCategoryFilter;
  List<CartItemModel> posCart = [];
  int? selectedHouseholdId;

  // Reports State (dữ liệu theo kỳ do máy chủ tổng hợp)
  String reportGranularity = 'DAY'; // 'DAY', 'WEEK', 'MONTH', 'YEAR'
  String reportAnchorDate = AppFormatters.todayIsoDate();
  PeriodReportSummary? reportSummary;
  List<OrderRecordModel> reportOrders = [];
  List<CashTxModel> reportCash = [];
  bool isLoadingReport = false;
  String? reportError;

  // Location & Daily Market Price State
  String userRegion = 'SOUTH'; // NORTH, CENTRAL, SOUTH, HIGHLANDS
  String userProvince = 'TP. Hồ Chí Minh';
  bool locationPermissionGranted = false;
  bool isDetectingLocation = false;
  bool isLoadingMarketPrices = false;
  String? locationErrorMessage;
  String? marketPriceErrorMessage;
  MarketPriceFeed? marketPriceFeed;
  bool marketAlertRead = false;

  bool isInitialized = false;

  void _handleUnauthorized() {
    if (currentUser != null && !_isLoggingOut) {
      sessionNotice = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
      logout();
    }
  }

  void clearSessionNotice() {
    sessionNotice = null;
  }

  String _errText(Object e) => e is ApiException ? e.message : e.toString();

  // ==================== KHỞI ĐỘNG & PHIÊN ====================

  Future<void> init() async {
    var shouldSyncInBackground = false;
    try {
      final savedTheme = await _tokenStorage.getThemeMode();
      final cachedStore = await _tokenStorage.getStoreConfig();
      if (cachedStore != null) storeConfig = cachedStore;
      if (savedTheme != null && savedTheme.isNotEmpty) {
        storeConfig = storeConfig.copyWith(themeMode: savedTheme);
      }

      final savedFontScale = await _tokenStorage.getFontScale();
      if (savedFontScale != null && savedFontScale >= 0.9 && savedFontScale <= 1.5) {
        fontScale = savedFontScale;
      }

      lastLoginIdentifier = await _tokenStorage.getLastIdentifier();
      rememberMePreference = await _tokenStorage.getRememberMe();
      _allPendingItems = await _tokenStorage.getPendingSyncQueue();
      lastReadMorningReportDate = await _tokenStorage.getLastReadMorningReportDate();

      final token = await _tokenStorage.getToken();
      final cachedUser = await _tokenStorage.getUser();

      if (token != null && token.isNotEmpty) {
        apiClient.setAccessToken(token);
        if (cachedUser != null) {
          // Mở app tức thì bằng phiên đã lưu, sau đó âm thầm đồng bộ với máy chủ
          currentUser = cachedUser;
          shouldSyncInBackground = true;
        } else {
          try {
            final profile = await authApi.getProfile();
            currentUser = profile;
            await _tokenStorage.saveUser(profile);
            await refreshData();
          } on ApiException catch (e) {
            if (e.statusCode == 401) {
              await _clearPersistedSession();
              apiClient.setAccessToken(null);
              currentUser = null;
            }
          } catch (_) {}
        }
      }
    } catch (_) {
      // Đảm bảo luôn kết thúc khởi tạo an toàn trên mọi nền tảng
    } finally {
      isInitialized = true;
      notifyListeners();
    }

    if (shouldSyncInBackground && isAuthenticated) {
      _verifyAndSyncSessionInBackground();
    }
  }

  Future<void> _verifyAndSyncSessionInBackground() async {
    try {
      final profile = await authApi.getProfile();
      if (!isAuthenticated) return;
      currentUser = profile;
      await _tokenStorage.saveUser(profile);
      await refreshData();
      await _autoSyncPending();
    } on ApiException catch (e) {
      if (e.statusCode == 401 && isAuthenticated && !_isLoggingOut) {
        sessionNotice = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
        await logout();
      }
      // Lỗi mạng / server cold-start: giữ nguyên phiên đăng nhập
    } catch (_) {}
  }

  Future<void> _clearPersistedSession() async {
    await _tokenStorage.clearToken();
    await _tokenStorage.clearUser();
    await _tokenStorage.clearStoreConfig();
  }

  Future<void> _startSession(UserModel user, String? token, {required bool remember}) async {
    if (token != null && token.isNotEmpty) {
      apiClient.setAccessToken(token);
      if (remember) {
        await _tokenStorage.saveToken(token);
        await _tokenStorage.saveUser(user);
      } else {
        await _tokenStorage.clearToken();
        await _tokenStorage.clearUser();
      }
    }
    currentUser = user;
    sessionNotice = null;
  }

  // ==================== ĐĂNG KÝ / ĐĂNG NHẬP / KHÔI PHỤC ====================

  String? _verifiedOtpCode;

  Future<Map<String, dynamic>> sendRegisterOtp({
    required String email,
    String? phone,
  }) async {
    try {
      final res = await authApi.sendRegisterOtp(email: email, phone: phone);
      return {
        'success': true,
        'otp': res['simulatedOtp'] as String? ?? '',
        'destination': (res['destination'] as String?) ?? email.trim().toLowerCase(),
        'message': (res['message'] as String?) ?? '',
      };
    } catch (e) {
      return {'success': false, 'error': _errText(e)};
    }
  }

  Future<String?> registerUser({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required String storeName,
    required String otpCode,
    String recoveryChannel = 'email',
  }) async {
    try {
      final res = await authApi.register(
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
        storeName: storeName,
        otpCode: otpCode,
        recoveryChannel: recoveryChannel,
      );
      await _startSession(res['user'] as UserModel, res['accessToken'] as String?, remember: true);
      await _tokenStorage.saveLastIdentifier(phone.trim());
      await _tokenStorage.saveRememberMe(true);
      lastLoginIdentifier = phone.trim();
      rememberMePreference = true;

      if (storeName.trim().isNotEmpty) {
        await updateStoreConfig(storeConfig.copyWith(storeName: storeName.trim()));
      }
      await refreshData();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      // Request trước đã tạo xong trên server nhưng client bị timeout → thử đăng nhập
      if (e.statusCode == 409) {
        final loginErr = await loginUser(identifier: phone, password: password);
        if (loginErr == null) return null;
      }
      return e.message;
    } catch (e) {
      return 'Không thể kết nối máy chủ: $e';
    }
  }

  Future<String?> loginUser({
    required String identifier,
    required String password,
    bool rememberMe = true,
  }) async {
    try {
      final res = await authApi.login(identifier: identifier, password: password);
      await _startSession(res['user'] as UserModel, res['accessToken'] as String?,
          remember: rememberMe);
      await _tokenStorage.saveLastIdentifier(identifier.trim());
      await _tokenStorage.saveRememberMe(rememberMe);
      lastLoginIdentifier = identifier.trim();
      rememberMePreference = rememberMe;

      await refreshData();
      if (currentUser!.storeName.isNotEmpty &&
          storeConfig.storeName == 'HỘ KINH DOANH CỦA TÔI') {
        storeConfig = storeConfig.copyWith(storeName: currentUser!.storeName);
      }
      notifyListeners();
      await _autoSyncPending();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Không thể đăng nhập: $e';
    }
  }

  /// Đăng xuất. Hàng đợi offline được giữ lại theo tài khoản để không mất đơn chưa đồng bộ.
  Future<void> logout() async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;
    try {
      await _clearPersistedSession();
      apiClient.setAccessToken(null);
      currentUser = null;

      // Xóa sạch dữ liệu nghiệp vụ trong RAM để tránh rò rỉ giữa các tài khoản
      categories = [];
      suppliers = [];
      products = [];
      households = [];
      orders = [];
      cashTransactions = [];
      posCart = [];
      staffAccounts = [];
      reportSummary = null;
      reportOrders = [];
      reportCash = [];
      lastCompletedOrder = null;
      _serverFundBalance = null;

      selectedCategoryId = null;
      selectedSupplierId = null;
      selectedHouseholdId = null;
      posCategoryFilter = null;
      posOrderType = 'SALE';
      expandedNodeKeys.clear();
      storeConfig = StoreConfig(themeMode: storeConfig.themeMode);
      _verifiedOtpCode = null;
      notifyListeners();
    } finally {
      _isLoggingOut = false;
    }
  }

  Future<Map<String, dynamic>> requestPasswordRecovery({
    required String identifier,
    String channel = 'email',
  }) async {
    try {
      final res = await authApi.sendRecoveryOtp(identifier: identifier, channel: channel);
      return {
        'success': true,
        'otp': res['simulatedOtp'] as String? ?? '',
        'destination': (res['target'] as String?) ?? identifier,
        'message': (res['message'] as String?) ?? '',
      };
    } catch (e) {
      return {'success': false, 'error': _errText(e)};
    }
  }

  Future<bool> verifyRecoveryOtp({required String identifier, required String code}) async {
    try {
      final res = await authApi.verifyRecoveryOtp(identifier: identifier, code: code);
      if (res['success'] == true) {
        _verifiedOtpCode = code.trim();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> resetPassword({
    required String identifier,
    required String newPassword,
    String? code,
  }) async {
    try {
      final res = await authApi.resetPassword(
        identifier: identifier.trim().toLowerCase(),
        code: code?.trim() ?? _verifiedOtpCode ?? '',
        newPassword: newPassword,
      );
      if (res['success'] == true) {
        _verifiedOtpCode = null;
        notifyListeners();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // ==================== CHỈ SỐ TỔNG HỢP ====================

  int get totalCashBalance {
    if (_serverFundBalance != null) return _serverFundBalance!;
    var balance = 0;
    for (final tx in cashTransactions) {
      balance += tx.flow == 'IN' ? tx.amount : -tx.amount;
    }
    return balance;
  }

  int get totalHouseholdDebt => households.fold(0, (sum, h) => sum + h.currentDebt);

  int get totalContainerOwed => households.fold(0, (sum, h) => sum + h.containerOwed);

  /// Mặt hàng tồn dưới ngưỡng cảnh báo (mặc định 10)
  List<ProductModel> get criticalLowStockProducts =>
      products.where((p) => p.isLowStock).toList()
        ..sort((a, b) => a.stockQty.compareTo(b.stockQty));

  int get outOfStockCount => products.where((p) => p.isOutOfStock).length;

  int get totalInventoryCostValue =>
      products.fold(0, (sum, p) => sum + (p.stockQty * p.costPrice).round());

  /// Mặt hàng sắp hết hạn hoặc đã quá hạn sử dụng (<= 30 ngày)
  List<ProductModel> get expiringSoonProducts => products.where((p) => p.isExpiringSoon).toList()
    ..sort((a, b) => (a.daysUntilExpiry ?? 999).compareTo(b.daysUntilExpiry ?? 999));

  String get yesterdayIsoDate =>
      AppFormatters.toIsoDate(nowProvider().subtract(const Duration(days: 1)));

  /// Sau 6h sáng hằng ngày, báo cáo tổng kết ngày hôm trước sẵn sàng
  bool get isMorningReportReady => nowProvider().hour >= 6;

  bool get hasUnreadMorningReport =>
      isAuthenticated && isMorningReportReady && lastReadMorningReportDate != yesterdayIsoDate;

  DailyReportSummary computeDailySummary(String dateIso) {
    bool onDay(String s) => s.length >= 10 && s.substring(0, 10) == dateIso;
    final daySales = orders.where((o) => o.isSale && onDay(o.dateStr)).toList();
    final dayPurchases = orders.where((o) => !o.isSale && onDay(o.dateStr)).toList();
    final dayCash = cashTransactions.where((c) => onDay(c.dateStr)).toList();

    int sumCash(bool Function(CashTxModel) test) =>
        dayCash.where(test).fold<int>(0, (s, c) => s + c.amount);

    final totalRevenue = daySales.fold<int>(0, (s, o) => s + o.totalAmount);
    final totalCogs = daySales.fold<int>(0, (s, o) => s + o.cogs);
    final operatingExpense =
        sumCash((c) => c.flow == 'OUT' && c.category == 'OPERATING_EXPENSE');

    // Người bán không xem được sổ quỹ: ước tính tiền thu từ chính các đơn bán trong ngày
    final hasCashData = dayCash.isNotEmpty || isOwner;
    final salePaidCash = daySales
        .where((o) => o.paymentMethod != 'BANK')
        .fold<int>(0, (s, o) => s + o.paidAmount);
    final salePaidBank = daySales
        .where((o) => o.paymentMethod == 'BANK')
        .fold<int>(0, (s, o) => s + o.paidAmount);

    return DailyReportSummary(
      dateIso: dateIso,
      saleOrderCount: daySales.length,
      purchaseOrderCount: dayPurchases.length,
      totalRevenue: totalRevenue,
      totalCogs: totalCogs,
      grossProfit: totalRevenue - totalCogs,
      operatingExpense: operatingExpense,
      netProfit: totalRevenue - totalCogs - operatingExpense,
      newDebtAmount: daySales.fold<int>(0, (s, o) => s + o.debtAmount),
      debtCollectedAmount: sumCash((c) => c.flow == 'IN' && c.category == 'DEBT_COLLECTION'),
      cashIn: hasCashData ? sumCash((c) => c.flow == 'IN' && c.method != 'BANK') : salePaidCash,
      bankIn: hasCashData ? sumCash((c) => c.flow == 'IN' && c.method == 'BANK') : salePaidBank,
      cashOut: sumCash((c) => c.flow == 'OUT'),
      totalCurrentHouseholdDebt: totalHouseholdDebt,
    );
  }

  DailyReportSummary get yesterdayMorningReport => computeDailySummary(yesterdayIsoDate);

  DailyReportSummary get todayCashDrawerSummary =>
      computeDailySummary(AppFormatters.toIsoDate(nowProvider()));

  Future<void> markMorningReportRead() async {
    lastReadMorningReportDate = yesterdayIsoDate;
    await _tokenStorage.saveLastReadMorningReportDate(yesterdayIsoDate);
    notifyListeners();
  }

  Future<void> openYesterdayMorningReport() async {
    reportGranularity = 'DAY';
    reportAnchorDate = yesterdayIsoDate;
    await markMorningReportRead();
    await loadReportPeriod();
  }

  // ==================== HÀNG ĐỢI OFFLINE ====================

  String get _userKey => currentUser == null ? '' : '${currentUser!.id}';

  /// Bản ghi chờ đồng bộ của tài khoản đang đăng nhập
  List<Map<String, dynamic>> get pendingSyncQueue =>
      _allPendingItems.where((i) => (i['userKey'] ?? '') == _userKey).toList();

  int get pendingSyncCount => pendingSyncQueue.length;

  /// Mã định danh ngẫu nhiên (UUID v4) dùng làm khóa chống ghi trùng đơn
  static String generateClientUuid() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  /// Mất kết nối hoàn toàn (an toàn để xếp hàng mọi loại phiếu)
  bool _isNoConnection(ApiException e) => e.statusCode == 0;

  /// Có thể máy chủ đã nhận nhưng phản hồi lỗi (timeout / cold start). Chỉ an toàn
  /// để gửi lại với thao tác có khóa chống trùng (đơn hàng).
  bool _isAmbiguousServerError(ApiException e) =>
      e.statusCode == 408 || e.statusCode >= 502;

  Future<void> _persistQueue() => _tokenStorage.savePendingSyncQueue(_allPendingItems);

  Future<void> _enqueuePendingSync({
    required String type,
    required String summary,
    required Map<String, dynamic> payload,
    String? clientUuid,
  }) async {
    _allPendingItems.add({
      'id': clientUuid ?? generateClientUuid(),
      'userKey': _userKey,
      'type': type,
      'summary': summary,
      'createdAt': DateTime.now().toIso8601String(),
      'payload': payload,
    });
    await _persistQueue();
    notifyListeners();
  }

  /// Bỏ một bản ghi lỗi khỏi hàng đợi (VD: mặt hàng đã bị xóa)
  Future<void> discardPendingItem(String id) async {
    _allPendingItems.removeWhere((i) => i['id'] == id && (i['userKey'] ?? '') == _userKey);
    await _persistQueue();
    notifyListeners();
  }

  Future<void> _autoSyncPending() async {
    if (pendingSyncCount > 0 && !isSyncingPending) {
      await syncPendingQueue();
    }
  }

  /// Gửi lại các bản ghi đang chờ lên máy chủ
  Future<SyncResult> syncPendingQueue() async {
    final mine = pendingSyncQueue;
    if (isSyncingPending || mine.isEmpty) return (synced: 0, failed: 0, error: null);
    isSyncingPending = true;
    notifyListeners();

    var synced = 0;
    var failed = 0;
    String? lastErr;
    final doneIds = <String>{};

    try {
      for (final item in mine) {
        final type = item['type'] as String? ?? '';
        final payload = Map<String, dynamic>.from(item['payload'] as Map? ?? {});
        try {
          if (type == 'ORDER_CHECKOUT') {
            await orderApi.checkout(
              orderType: payload['orderType'] as String? ?? 'SALE',
              items: (payload['items'] as List? ?? [])
                  .whereType<Map>()
                  .map((m) => Map<String, dynamic>.from(m))
                  .toList(),
              clientUuid: payload['clientUuid'] as String? ?? item['id'] as String,
              discount: (payload['discount'] as num?)?.toInt() ?? 0,
              paidAmount: (payload['paidAmount'] as num?)?.toInt() ?? 0,
              paymentMethod: payload['paymentMethod'] as String? ?? 'CASH',
              householdId: (payload['householdId'] as num?)?.toInt(),
              buyerMemberName: payload['buyerMemberName'] as String?,
              supplierId: (payload['supplierId'] as num?)?.toInt(),
              containerOwedDelta: (payload['containerOwedDelta'] as num?)?.toInt() ?? 0,
              note: payload['note'] as String? ?? '',
              dateStr: payload['dateStr'] as String?,
            );
          } else if (type == 'SUPPLIER_DEBT_PAY') {
            await catalogApi.paySupplierDebt(
              (payload['supplierId'] as num).toInt(),
              amount: (payload['amount'] as num).toInt(),
              note: payload['note'] as String? ?? '',
              paymentMethod: payload['paymentMethod'] as String? ?? 'CASH',
            );
          } else if (type == 'MANUAL_CASH') {
            await cashflowApi.createCashTransaction(CashTxModel(
              id: 0,
              dateStr: payload['dateStr'] as String? ?? AppFormatters.todayIsoDate(),
              flow: payload['flow'] as String? ?? 'OUT',
              category: payload['category'] as String? ?? 'OPERATING_EXPENSE',
              method: payload['method'] as String? ?? 'CASH',
              amount: (payload['amount'] as num?)?.toInt() ?? 0,
              note: payload['note'] as String? ?? '',
            ));
          }
          synced++;
          doneIds.add(item['id'] as String);
        } catch (e) {
          failed++;
          lastErr = _errText(e);
          item['lastError'] = lastErr;
          // Mất mạng giữa chừng: dừng, giữ nguyên thứ tự để lần sau gửi tiếp
          if (e is ApiException && (_isNoConnection(e) || _isAmbiguousServerError(e))) break;
        }
      }

      _allPendingItems.removeWhere((i) => doneIds.contains(i['id']));
      await _persistQueue();
    } finally {
      isSyncingPending = false;
      notifyListeners();
    }
    if (synced > 0) await refreshData();
    return (synced: synced, failed: failed, error: lastErr);
  }

  /// Tổng số thông báo chưa đọc
  int get totalAlertCount =>
      criticalLowStockProducts.length +
      expiringSoonProducts.length +
      ((marketPriceFeed != null && !marketAlertRead) ? 1 : 0) +
      (hasUnreadMorningReport ? 1 : 0) +
      (pendingSyncCount > 0 ? 1 : 0);

  Future<void> setFontScale(double scale) async {
    fontScale = scale.clamp(1.0, 1.35);
    await _tokenStorage.saveFontScale(fontScale);
    notifyListeners();
  }

  // ==================== ĐƠN HÀNG ====================

  Future<String?> cancelOrder(int orderId) async {
    try {
      await orderApi.cancelOrder(orderId);
      await refreshData();
      if (reportSummary != null || reportOrders.isNotEmpty) await loadReportPeriod();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  // ==================== NHÂN VIÊN ====================

  Future<void> loadStaffAccounts() async {
    if (!isOwner) return;
    try {
      staffAccounts = await authApi.getStaffList();
      notifyListeners();
    } catch (_) {}
  }

  Future<String?> createStaffAccount({
    required String fullName,
    required String phone,
    required String password,
  }) async {
    try {
      final created =
          await authApi.createStaff(fullName: fullName, phone: phone, password: password);
      staffAccounts.insert(0, created);
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  Future<String?> deleteStaffAccount(int staffId) async {
    try {
      await authApi.deleteStaff(staffId);
      staffAccounts.removeWhere((s) => s.id == staffId);
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  // ==================== GIÁ THỊ TRƯỜNG ====================

  void markMarketAlertRead() {
    if (!marketAlertRead) {
      marketAlertRead = true;
      notifyListeners();
    }
  }

  Future<void> detectLocationAndLoadMarketPrices({bool requestPermission = true}) async {
    isDetectingLocation = true;
    locationErrorMessage = null;
    notifyListeners();

    final result = await locationService.detectUserLocation(requestPermission: requestPermission);
    locationPermissionGranted = result.granted;
    if (result.granted) {
      userRegion = result.region;
      userProvince = result.province;
    } else {
      locationErrorMessage = result.errorMessage;
    }

    isDetectingLocation = false;
    notifyListeners();
    await loadMarketPrices();
  }

  Future<void> selectManualRegion(String region, {String? province}) async {
    userRegion = region;
    userProvince = province ??
        switch (region) {
          'NORTH' => 'Hà Nội',
          'CENTRAL' => 'Đà Nẵng',
          'HIGHLANDS' => 'Đắk Lắk',
          _ => 'TP. Hồ Chí Minh',
        };
    locationErrorMessage = null;
    marketAlertRead = false;
    notifyListeners();
    await loadMarketPrices();
  }

  Future<void> loadMarketPrices() async {
    isLoadingMarketPrices = true;
    marketPriceErrorMessage = null;
    notifyListeners();
    try {
      final feed = await marketPriceApi.getDailyPrices(region: userRegion, province: userProvince);
      if (marketPriceFeed?.updatedDate != feed.updatedDate ||
          marketPriceFeed?.region != feed.region) {
        marketAlertRead = false;
      }
      marketPriceFeed = feed;
    } catch (e) {
      marketPriceErrorMessage = e is ApiException
          ? e.message
          : 'Không thể tải giá thị trường lúc này: $e';
    } finally {
      isLoadingMarketPrices = false;
      notifyListeners();
    }
  }

  // ==================== CÂY DANH MỤC & BỘ LỌC ====================

  List<int> getCategorySubtreeIds(int? rootId) {
    if (rootId == null) return [];
    final result = <int>[];
    final queue = <int>[rootId];
    while (queue.isNotEmpty) {
      final curr = queue.removeAt(0);
      if (!result.contains(curr)) {
        result.add(curr);
        queue.addAll(categories.where((c) => c.parentId == curr).map((c) => c.id));
      }
    }
    return result;
  }

  String getCategoryDepthLabel(CategoryNode cat) {
    var depth = 0;
    CategoryNode? curr = cat;
    var guard = 0;
    while (curr?.parentId != null && guard < 10) {
      depth++;
      curr = categories.where((c) => c.id == curr!.parentId).firstOrNull;
      guard++;
    }
    return '${'— ' * depth}${cat.icon} ${cat.name}';
  }

  void toggleNodeExpand(String key) {
    if (!expandedNodeKeys.remove(key)) expandedNodeKeys.add(key);
    notifyListeners();
  }

  void selectTreeFilter({int? categoryId, int? supplierId}) {
    selectedCategoryId = categoryId;
    selectedSupplierId = supplierId;
    notifyListeners();
  }

  void setTreeMode(String mode) {
    treeMode = mode;
    selectedCategoryId = null;
    selectedSupplierId = null;
    notifyListeners();
  }

  void setPosCategoryFilter(int? catId) {
    posCategoryFilter = catId;
    notifyListeners();
  }

  // ==================== BÁO CÁO THEO KỲ ====================

  void setReportGranularity(String gran) {
    reportGranularity = gran;
    notifyListeners();
    loadReportPeriod();
  }

  void setReportAnchorDate(String isoDate) {
    reportAnchorDate = isoDate;
    notifyListeners();
    loadReportPeriod();
  }

  /// Khoảng ngày [start, end] (bao gồm) của kỳ báo cáo hiện tại
  static ({String start, String end}) periodRange(String granularity, String anchorIso) {
    final a = DateTime.tryParse(anchorIso) ?? DateTime.now();
    final day = DateTime(a.year, a.month, a.day);
    switch (granularity) {
      case 'WEEK':
        final monday = day.subtract(Duration(days: day.weekday - 1));
        return (
          start: AppFormatters.toIsoDate(monday),
          end: AppFormatters.toIsoDate(monday.add(const Duration(days: 6))),
        );
      case 'MONTH':
        return (
          start: AppFormatters.toIsoDate(DateTime(a.year, a.month, 1)),
          end: AppFormatters.toIsoDate(DateTime(a.year, a.month + 1, 0)),
        );
      case 'YEAR':
        return (
          start: AppFormatters.toIsoDate(DateTime(a.year, 1, 1)),
          end: AppFormatters.toIsoDate(DateTime(a.year, 12, 31)),
        );
      case 'DAY':
      default:
        final iso = AppFormatters.toIsoDate(day);
        return (start: iso, end: iso);
    }
  }

  /// Tải số liệu kỳ báo cáo từ máy chủ (tổng hợp toàn bộ dữ liệu, không giới hạn 200 bản ghi)
  Future<void> loadReportPeriod() async {
    if (!isAuthenticated) return;
    final range = periodRange(reportGranularity, reportAnchorDate);
    isLoadingReport = true;
    reportError = null;
    notifyListeners();
    try {
      final futures = <Future>[
        orderApi
            .getOrders(startDate: range.start, endDate: range.end, limit: 500)
            .then((v) => reportOrders = v),
      ];
      if (isOwner) {
        futures.add(cashflowApi
            .getPeriodSummary(startDate: range.start, endDate: range.end)
            .then((v) => reportSummary = v));
        futures.add(cashflowApi
            .getCashTransactions(startDate: range.start, endDate: range.end, limit: 500)
            .then((v) => reportCash = v));
      } else {
        reportSummary = null;
        reportCash = [];
      }
      await Future.wait(futures);
    } catch (e) {
      reportError = _errText(e);
    } finally {
      isLoadingReport = false;
      notifyListeners();
    }
  }

  /// Chốt két cuối ca: ghi phiếu điều chỉnh nếu tiền đếm được lệch với hệ thống
  Future<({CloseDrawerResult? result, String? error})> closeCashDrawer({
    required int countedCash,
    String? note,
  }) async {
    try {
      final result = await cashflowApi.closeDrawer(countedCash: countedCash, note: note);
      await refreshData();
      return (result: result, error: null);
    } catch (e) {
      return (result: null, error: _errText(e));
    }
  }

  // ==================== GIAO DIỆN & CÀI ĐẶT CỬA HÀNG ====================

  ThemeMode get themeMode => switch (storeConfig.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> setThemeMode(ThemeMode mode) async {
    final modeStr = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      _ => 'system',
    };
    storeConfig = storeConfig.copyWith(themeMode: modeStr);
    await _tokenStorage.saveThemeMode(modeStr);
    notifyListeners();
  }

  Future<void> toggleThemeMode() async {
    await setThemeMode(switch (themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      _ => ThemeMode.system,
    });
  }

  /// Lưu cài đặt cửa hàng (tên, ngân hàng nhận VietQR). Chỉ Chủ hộ được thay đổi.
  Future<String?> updateStoreConfig(StoreConfig newConfig) async {
    if (isAuthenticated && !isOwner) {
      return 'Chỉ Chủ hộ mới được thay đổi cài đặt cửa hàng.';
    }
    storeConfig = newConfig;
    await _tokenStorage.saveThemeMode(newConfig.themeMode);
    String? err;
    if (isAuthenticated) {
      try {
        final updated = await settingsApi.updateSettings(newConfig);
        storeConfig = updated.copyWith(themeMode: newConfig.themeMode);
        await _tokenStorage.saveStoreConfig(storeConfig);
      } catch (e) {
        err = _errText(e);
      }
    }
    notifyListeners();
    return err;
  }

  // ==================== DANH MỤC ====================

  Future<String?> saveCategory({
    int? editId,
    required String name,
    required String icon,
    int? parentId,
  }) async {
    try {
      if (editId != null) {
        final updated = await catalogApi.updateCategory(
          editId,
          name: name,
          icon: icon,
          parentId: parentId,
          includeParentId: true,
        );
        final idx = categories.indexWhere((c) => c.id == editId);
        if (idx != -1) categories[idx] = updated;
      } else {
        final created = await catalogApi.createCategory(name: name, icon: icon, parentId: parentId);
        categories.add(created);
        expandedNodeKeys.add('cat-${created.id}');
        if (parentId != null) expandedNodeKeys.add('cat-$parentId');
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  Future<String?> deleteCategory(int categoryId) async {
    try {
      await catalogApi.deleteCategory(categoryId);
      final subtreeIds = getCategorySubtreeIds(categoryId);
      categories.removeWhere((c) => subtreeIds.contains(c.id));
      for (var i = 0; i < suppliers.length; i++) {
        suppliers[i] = suppliers[i].copyWith(
          categoryIds: suppliers[i].categoryIds.where((cid) => !subtreeIds.contains(cid)).toList(),
        );
      }
      if (selectedCategoryId != null && subtreeIds.contains(selectedCategoryId)) {
        selectedCategoryId = null;
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  // ==================== NHÀ CUNG CẤP ====================

  /// [payableDebt] chỉ dùng làm nợ đầu kỳ khi tạo mới; khi sửa công nợ không đổi.
  Future<String?> saveSupplier({
    int? editId,
    required String name,
    required String phone,
    required String address,
    int payableDebt = 0,
    required List<int> categoryIds,
  }) async {
    try {
      if (editId != null) {
        final updated = await catalogApi.updateSupplier(
          editId,
          name: name,
          phone: phone,
          address: address,
          categoryIds: categoryIds,
        );
        final idx = suppliers.indexWhere((s) => s.id == editId);
        if (idx != -1) suppliers[idx] = updated;
      } else {
        final created = await catalogApi.createSupplier(
          name: name,
          phone: phone,
          address: address,
          payableDebt: payableDebt,
          categoryIds: categoryIds,
        );
        suppliers.add(created);
        expandedNodeKeys.add('sup-${created.id}');
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  Future<String?> deleteSupplier(int supplierId) async {
    try {
      await catalogApi.deleteSupplier(supplierId);
      suppliers.removeWhere((s) => s.id == supplierId);
      if (selectedSupplierId == supplierId) selectedSupplierId = null;
      for (var i = 0; i < products.length; i++) {
        final p = products[i];
        if (p.primarySupplierId == supplierId || p.supplierIds.contains(supplierId)) {
          products[i] = p.copyWith(
            primarySupplierId: p.primarySupplierId == supplierId ? 0 : p.primarySupplierId,
            supplierIds: p.supplierIds.where((id) => id != supplierId).toList(),
          );
        }
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  Future<({List<SupplierLedgerEntry> entries, String? error})> loadSupplierLedger(
    int supplierId,
  ) async {
    try {
      return (entries: await catalogApi.getSupplierLedger(supplierId), error: null);
    } catch (e) {
      return (entries: <SupplierLedgerEntry>[], error: _errText(e));
    }
  }

  // ==================== MẶT HÀNG ====================

  Future<String?> saveProduct({
    int? editId,
    required String name,
    required String sku,
    required int categoryId,
    required int primarySupplierId,
    required List<int> supplierIds,
    required String baseUnit,
    required double stockQty,
    double minStock = 5,
    required int costPrice,
    required int retailPrice,
    required String packUnitName,
    required double packRate,
    required int packPrice,
    required bool trackReturnableShell,
    required String specNote,
    String? expiryDate,
  }) async {
    try {
      var resolvedCatId = categoryId;
      if (resolvedCatId <= 0 || !categories.any((c) => c.id == resolvedCatId)) {
        if (categories.isNotEmpty) {
          resolvedCatId = categories.first.id;
        } else {
          final autoCat = await catalogApi.createCategory(name: 'Danh mục chung', icon: '📦');
          categories.add(autoCat);
          expandedNodeKeys.add('cat-${autoCat.id}');
          resolvedCatId = autoCat.id;
        }
      }

      final mergedSups = <int>{...supplierIds};
      if (primarySupplierId > 0) mergedSups.add(primarySupplierId);

      final cleanPackName = packUnitName.trim();
      final model = ProductModel(
        id: editId ?? 0,
        sku: sku.trim(),
        name: name.trim(),
        categoryId: resolvedCatId,
        primarySupplierId: primarySupplierId,
        supplierIds: mergedSups.toList(),
        baseUnit: baseUnit.trim(),
        stockQty: stockQty,
        minStock: minStock,
        costPrice: costPrice,
        retailPrice: retailPrice,
        packUnitName: cleanPackName,
        packRate: cleanPackName.isNotEmpty && packRate > 0 ? packRate : 1.0,
        packPrice: cleanPackName.isNotEmpty ? packPrice : 0,
        trackReturnableShell: trackReturnableShell,
        specNote: specNote.trim(),
        expiryDate: (expiryDate == null || expiryDate.trim().isEmpty) ? null : expiryDate.trim(),
      );

      if (editId != null) {
        final saved = await productApi.updateProduct(editId, model);
        final idx = products.indexWhere((p) => p.id == editId);
        if (idx != -1) {
          products[idx] = saved;
        } else {
          products.insert(0, saved);
        }
      } else {
        final saved = await productApi.createProduct(model);
        products.insert(0, saved);
        // Bỏ bộ lọc cây nếu nó sẽ ẩn mất sản phẩm vừa tạo
        if (selectedCategoryId != null &&
            !getCategorySubtreeIds(selectedCategoryId).contains(saved.categoryId)) {
          selectedCategoryId = null;
        }
        if (selectedSupplierId != null &&
            saved.primarySupplierId != selectedSupplierId &&
            !saved.supplierIds.contains(selectedSupplierId)) {
          selectedSupplierId = null;
        }
      }

      for (var i = 0; i < suppliers.length; i++) {
        if (mergedSups.contains(suppliers[i].id) &&
            !suppliers[i].categoryIds.contains(resolvedCatId)) {
          suppliers[i] =
              suppliers[i].copyWith(categoryIds: [...suppliers[i].categoryIds, resolvedCatId]);
        }
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  Future<String?> deleteProduct(int productId) async {
    try {
      await productApi.deleteProduct(productId);
      products.removeWhere((p) => p.id == productId);
      posCart.removeWhere((item) => item.product.id == productId);
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  /// Kiểm kê / hao hụt (không dùng để nhập hàng: nhập hàng phải qua POS "Nhập kho" để có giá vốn)
  Future<String?> adjustProductStock(
    int productId, {
    required String operation, // 'ADD', 'SUBTRACT', 'SET'
    required double quantity,
    required String reason,
    String? note,
  }) async {
    try {
      await productApi.adjustStock(
        productId,
        operation: operation,
        quantity: max(0.0, quantity),
        reason: reason,
        note: note,
      );
      await refreshData();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  // ==================== BÁN HÀNG / NHẬP KHO (POS) ====================

  void setPosOrderType(String type) {
    // Người bán chỉ được bán hàng
    posOrderType = isOwner ? type : 'SALE';
    posCart = posCart
        .map((item) => item.copyWith(
            customUnitPrice: _resolveUnitPrice(item.product, item.usePackUnit, posOrderType)))
        .toList();
    notifyListeners();
  }

  int _resolveUnitPrice(ProductModel p, bool usePack, String orderType) {
    if (orderType == 'SALE') {
      if (usePack) return p.packPrice > 0 ? p.packPrice : (p.retailPrice * p.packRate).round();
      return p.retailPrice;
    }
    return usePack ? (p.costPrice * p.packRate).round() : p.costPrice;
  }

  void addProductToCart(ProductModel product, {bool? forcePackUnit}) {
    final idx = posCart.indexWhere((c) => c.product.id == product.id);
    if (idx != -1) {
      posCart[idx] = posCart[idx].copyWith(qty: posCart[idx].qty + 1);
    } else {
      final usePack = (forcePackUnit ?? false) && product.hasPackUnit;
      posCart.add(CartItemModel(
        product: product,
        usePackUnit: usePack,
        qty: 1,
        customUnitPrice: _resolveUnitPrice(product, usePack, posOrderType),
      ));
    }
    notifyListeners();
  }

  void updateCartItem(int index, {bool? usePackUnit, double? qty, int? customUnitPrice}) {
    if (index < 0 || index >= posCart.length) return;
    final curr = posCart[index];
    if (qty != null && qty <= 0) {
      posCart.removeAt(index);
      notifyListeners();
      return;
    }
    var nextPrice = customUnitPrice ?? curr.customUnitPrice;
    if (usePackUnit != null && usePackUnit != curr.usePackUnit) {
      nextPrice = _resolveUnitPrice(curr.product, usePackUnit, posOrderType);
    }
    posCart[index] = curr.copyWith(usePackUnit: usePackUnit, qty: qty, customUnitPrice: nextPrice);
    notifyListeners();
  }

  void clearCart() {
    posCart.clear();
    notifyListeners();
  }

  int get posSubtotal => posCart.fold(0, (sum, item) => sum + item.lineTotal);

  Future<String?> submitPosOrder({
    required int discount,
    required int paidAmount,
    required String paymentMethod,
    required String dateStr,
    int? householdId,
    String? buyerMemberName,
    int? supplierId,
    int containerOwedDelta = 0,
    String note = '',
  }) async {
    if (posCart.isEmpty) return 'Giỏ hàng đang trống.';
    if (posOrderType == 'PURCHASE' && !isOwner) {
      return 'Chỉ Chủ hộ mới được nhập kho.';
    }

    final isSale = posOrderType == 'SALE';
    final clampedDiscount = discount.clamp(0, posSubtotal);
    final finalTotal = max(0, posSubtotal - clampedDiscount);
    final paid = paidAmount.clamp(0, finalTotal);
    final clientUuid = generateClientUuid();

    final payload = <String, dynamic>{
      'orderType': posOrderType,
      'items': posCart
          .map((item) => {
                'productId': item.product.id,
                'quantity': item.qty,
                'isPack': item.usePackUnit,
                'price': item.customUnitPrice,
              })
          .toList(),
      'clientUuid': clientUuid,
      'discount': clampedDiscount,
      'paidAmount': paid,
      'paymentMethod': paymentMethod,
      'householdId': isSale ? householdId : null,
      'buyerMemberName': isSale ? buyerMemberName : null,
      'supplierId': isSale ? null : supplierId,
      'containerOwedDelta': isSale ? containerOwedDelta : 0,
      'note': note,
      'dateStr': dateStr,
    };

    try {
      final result = await orderApi.checkout(
        orderType: posOrderType,
        items: List<Map<String, dynamic>>.from(payload['items'] as List),
        clientUuid: clientUuid,
        discount: clampedDiscount,
        paidAmount: paid,
        paymentMethod: paymentMethod,
        householdId: payload['householdId'] as int?,
        buyerMemberName: payload['buyerMemberName'] as String?,
        supplierId: payload['supplierId'] as int?,
        containerOwedDelta: payload['containerOwedDelta'] as int,
        note: note,
        dateStr: dateStr,
      );

      lastOfflineQueuedNotice = null;
      lastCompletedOrder = result.order;
      posCart.clear();
      await refreshData();
      if (isSale && householdId != null && householdId > 0) {
        await loadHouseholdLedger(householdId);
      }
      return null;
    } on ApiException catch (e) {
      // Đơn có clientUuid nên gửi lại an toàn, máy chủ sẽ không tạo trùng
      if (_isNoConnection(e) || _isAmbiguousServerError(e)) {
        await _enqueuePendingSync(
          type: 'ORDER_CHECKOUT',
          clientUuid: clientUuid,
          summary: '${isSale ? "Đơn bán" : "Phiếu nhập"} (${AppFormatters.formatVnd(finalTotal)})',
          payload: payload,
        );
        posCart.clear();
        lastCompletedOrder = null;
        lastOfflineQueuedNotice =
            'Chưa kết nối được máy chủ: đã lưu tạm đơn (${AppFormatters.formatVnd(finalTotal)}) vào hàng đợi, sẽ tự gửi lại khi có mạng.';
        notifyListeners();
        return null;
      }
      return e.message;
    } catch (e) {
      return 'Lỗi tạo đơn hàng: $e';
    }
  }

  // ==================== SỔ NỢ HỘ GIA ĐÌNH ====================

  Future<void> loadHouseholdLedger(int householdId) async {
    try {
      final ledger = await householdApi.getLedger(householdId);
      final idx = households.indexWhere((h) => h.id == householdId);
      if (idx != -1) {
        households[idx] = households[idx].copyWith(ledger: ledger);
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Tạo/sửa hộ. Dư nợ & vỏ chỉ dùng làm số đầu kỳ khi tạo mới.
  Future<String?> saveHousehold({
    int? editId,
    required String name,
    required String headName,
    required String phone,
    required String address,
    required int creditLimit,
    int initDebt = 0,
    int initContainerOwed = 0,
    required List<String> extraMembers,
  }) async {
    final model = HouseholdModel(
      id: editId ?? 0,
      name: name.trim(),
      headName: headName.trim(),
      phone: phone.trim(),
      address: address.trim(),
      creditLimit: creditLimit,
      currentDebt: initDebt,
      containerOwed: initContainerOwed,
      members: <String>['$headName (Chủ hộ)', ...extraMembers],
    );

    try {
      if (editId != null) {
        final updated = await householdApi.updateHousehold(editId, model);
        final idx = households.indexWhere((h) => h.id == editId);
        if (idx != -1) households[idx] = updated.copyWith(ledger: households[idx].ledger);
      } else {
        final created = await householdApi.createHousehold(model);
        households.insert(0, created);
        selectedHouseholdId = created.id;
        await loadHouseholdLedger(created.id);
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  Future<String?> deleteHousehold(int householdId) async {
    try {
      await householdApi.deleteHousehold(householdId);
      households.removeWhere((h) => h.id == householdId);
      if (selectedHouseholdId == householdId) {
        selectedHouseholdId = households.isNotEmpty ? households.first.id : null;
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  Future<String?> collectHouseholdDebt({
    required int householdId,
    required int amount,
    required int containersReturned,
    required String method,
    required String note,
  }) async {
    final hh = households.where((h) => h.id == householdId).firstOrNull;
    if (hh == null) return 'Không tìm thấy hộ gia đình.';
    if (amount <= 0 && containersReturned <= 0) {
      return 'Vui lòng nhập số tiền thu hoặc số vỏ hoàn trả.';
    }
    if (amount > hh.currentDebt) {
      return 'Số tiền thu (${AppFormatters.formatVnd(amount)}) lớn hơn dư nợ hiện tại (${AppFormatters.formatVnd(hh.currentDebt)}).';
    }
    if (containersReturned > hh.containerOwed) {
      return 'Số vỏ trả ($containersReturned) nhiều hơn số vỏ đang giữ (${hh.containerOwed}).';
    }

    try {
      await householdApi.collectDebt(
        householdId,
        amount: amount,
        containersReturned: containersReturned,
        actorName: currentUser?.fullName,
        method: method,
        note: note,
      );
      await refreshData();
      await loadHouseholdLedger(householdId);
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  /// Ghi nợ không qua đơn hàng (VD: cho mượn tiền, nợ cũ chưa ghi sổ)
  Future<String?> addHouseholdDebt({
    required int householdId,
    required int amount,
    required String description,
  }) async {
    if (amount <= 0) return 'Số tiền ghi nợ phải lớn hơn 0.';
    try {
      await householdApi.addDebt(
        householdId,
        amount: amount,
        actorName: currentUser?.fullName,
        description: description.trim().isEmpty ? 'Ghi nợ thêm' : description.trim(),
      );
      await refreshData();
      await loadHouseholdLedger(householdId);
      return null;
    } catch (e) {
      return _errText(e);
    }
  }

  // ==================== PHIẾU THU CHI & TRẢ NỢ NCC ====================

  Future<String?> addManualCashTransaction({
    required String flow,
    required String category,
    required int amount,
    required String method,
    required String note,
  }) async {
    final dateStr = '${AppFormatters.todayIsoDate()} ${AppFormatters.currentTimeHm()}';
    final resolvedNote = note.trim().isEmpty
        ? (flow == 'IN' ? 'Phiếu thu bổ sung' : 'Chi phí vận hành cửa hàng')
        : note.trim();

    try {
      await cashflowApi.createCashTransaction(CashTxModel(
        id: 0,
        dateStr: dateStr,
        flow: flow,
        category: category,
        method: method,
        amount: amount,
        note: resolvedNote,
      ));
      lastOfflineQueuedNotice = null;
      await refreshData();
      return null;
    } on ApiException catch (e) {
      // Phiếu thu chi không có khóa chống trùng: chỉ xếp hàng khi chắc chắn chưa gửi được
      if (_isNoConnection(e)) {
        await _enqueuePendingSync(
          type: 'MANUAL_CASH',
          summary: '${flow == "IN" ? "Phiếu thu" : "Phiếu chi"} (${AppFormatters.formatVnd(amount)})',
          payload: {
            'dateStr': dateStr,
            'flow': flow,
            'category': category,
            'method': method,
            'amount': amount,
            'note': resolvedNote,
          },
        );
        lastOfflineQueuedNotice =
            'Mất mạng: Đã lưu tạm phiếu (${AppFormatters.formatVnd(amount)}) vào hàng đợi đồng bộ.';
        notifyListeners();
        return null;
      }
      return e.message;
    } catch (e) {
      return 'Lỗi lưu phiếu thu chi: $e';
    }
  }

  Future<String?> paySupplierDebt({
    required int supplierId,
    required int amount,
    required String method,
    required String note,
  }) async {
    final sup = suppliers.where((s) => s.id == supplierId).firstOrNull;
    final resolvedNote = note.trim().isEmpty
        ? 'Trả nợ tiền hàng cho ${sup?.name ?? "nhà cung cấp"}'
        : note.trim();
    try {
      await catalogApi.paySupplierDebt(
        supplierId,
        amount: amount,
        note: resolvedNote,
        paymentMethod: method,
      );
      lastOfflineQueuedNotice = null;
      await refreshData();
      return null;
    } on ApiException catch (e) {
      if (_isNoConnection(e)) {
        await _enqueuePendingSync(
          type: 'SUPPLIER_DEBT_PAY',
          summary: 'Trả nợ NCC (${AppFormatters.formatVnd(amount)})',
          payload: {
            'supplierId': supplierId,
            'amount': amount,
            'note': resolvedNote,
            'paymentMethod': method,
          },
        );
        lastOfflineQueuedNotice =
            'Mất mạng: Đã lưu tạm phiếu trả nợ (${AppFormatters.formatVnd(amount)}) vào hàng đợi.';
        notifyListeners();
        return null;
      }
      return e.message;
    } catch (e) {
      return 'Lỗi trả nợ nhà cung cấp: $e';
    }
  }

  // ==================== ĐỒNG BỘ TOÀN BỘ TỪ MÁY CHỦ ====================

  Future<String?> refreshData() async {
    if (!isAuthenticated) return null;
    isRefreshing = true;
    notifyListeners();
    String? firstError;
    void onErr(Object e) => firstError ??= _errText(e);

    try {
      final existingLedgers = {
        for (final h in households)
          if (h.ledger.isNotEmpty) h.id: h.ledger,
      };

      await Future.wait([
        catalogApi.getCategories().then((v) => categories = v).catchError((e) {
          onErr(e);
          return categories;
        }),
        catalogApi.getSuppliers().then((v) => suppliers = v).catchError((e) {
          onErr(e);
          return suppliers;
        }),
        productApi.getAllProducts().then((v) => products = v).catchError((e) {
          onErr(e);
          return products;
        }),
        householdApi.getHouseholds().then((v) {
          households = v
              .map((h) => existingLedgers.containsKey(h.id)
                  ? h.copyWith(ledger: existingLedgers[h.id])
                  : h)
              .toList();
          return households;
        }).catchError((e) {
          onErr(e);
          return households;
        }),
        orderApi.getOrders(limit: 200).then((v) => orders = v).catchError((e) {
          onErr(e);
          return orders;
        }),
        if (isOwner) ...[
          cashflowApi.getCashTransactions(limit: 200).then((v) => cashTransactions = v).catchError(
            (e) {
              onErr(e);
              return cashTransactions;
            },
          ),
          cashflowApi.getFundBalance().then((v) => _serverFundBalance = v).catchError((_) => null),
        ],
        settingsApi.getSettings().then((v) {
          storeConfig = v.copyWith(themeMode: storeConfig.themeMode);
          _tokenStorage.saveStoreConfig(storeConfig);
          return storeConfig;
        }).catchError((_) => storeConfig),
      ]);

      if (selectedHouseholdId != null && !households.any((h) => h.id == selectedHouseholdId)) {
        selectedHouseholdId = households.isNotEmpty ? households.first.id : null;
      } else if (selectedHouseholdId == null && households.isNotEmpty) {
        selectedHouseholdId = households.first.id;
      }
      if (selectedCategoryId != null && !categories.any((c) => c.id == selectedCategoryId)) {
        selectedCategoryId = null;
      }
      if (selectedSupplierId != null && !suppliers.any((s) => s.id == selectedSupplierId)) {
        selectedSupplierId = null;
      }
    } finally {
      isRefreshing = false;
      notifyListeners();
    }
    return firstError;
  }
}
