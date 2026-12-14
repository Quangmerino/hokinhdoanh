import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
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
import '../database/app_database.dart';
import '../models/models.dart';
import '../services/location_service.dart';
import '../storage/token_storage.dart';
import '../utils/formatters.dart';
import '../utils/security_helper.dart';

class BusinessController extends ChangeNotifier {
  final LocalSqliteDatabase _db = LocalSqliteDatabase.instance;
  final TokenStorage _tokenStorage = TokenStorage();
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

  static const double lowStockAlertThreshold = 10.0;

  BusinessController({ApiClient? client}) : apiClient = client ?? ApiClient() {
    apiClient.onUnauthorized = _handleUnauthorized;
  }

  UserModel? currentUser;
  bool get isAuthenticated => currentUser != null;
  bool get isOwner => currentUser?.isOwner ?? true;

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

  // Offline sync queue (lưu tạm bản ghi khi mất mạng để người dùng bấm đồng bộ)
  List<Map<String, dynamic>> pendingSyncQueue = [];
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

  // Reports State
  String reportGranularity = 'MONTH'; // 'DAY', 'WEEK', 'MONTH', 'YEAR'
  String reportAnchorDate = AppFormatters.todayIsoDate();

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

  Future<void> init() async {
    var shouldSyncInBackground = false;
    try {
      final savedTheme = await _tokenStorage.getThemeMode();
      final cachedStore = await _tokenStorage.getStoreConfig();
      if (cachedStore != null) {
        storeConfig = cachedStore;
      }
      if (savedTheme != null && savedTheme.isNotEmpty) {
        storeConfig = storeConfig.copyWith(themeMode: savedTheme);
      }

      final savedFontScale = await _tokenStorage.getFontScale();
      if (savedFontScale != null && savedFontScale >= 0.9 && savedFontScale <= 1.5) {
        fontScale = savedFontScale;
      }

      lastLoginIdentifier = await _tokenStorage.getLastIdentifier();
      rememberMePreference = await _tokenStorage.getRememberMe();
      pendingSyncQueue = await _tokenStorage.getPendingSyncQueue();
      lastReadMorningReportDate = await _tokenStorage.getLastReadMorningReportDate();

      String? token = await _tokenStorage.getToken();
      UserModel? cachedUser = await _tokenStorage.getUser();

      if (!kIsWeb) {
        if (token == null || token.isEmpty) {
          try {
            token = await _db.getAuthToken();
          } catch (_) {}
        }
        if (cachedUser == null) {
          try {
            cachedUser = await _db.getActiveSessionUser();
          } catch (_) {}
        }
      }

      if (token != null && token.isNotEmpty) {
        apiClient.setAccessToken(token);
        if (cachedUser != null) {
          // Mở app tức thì bằng phiên đã lưu, sau đó âm thầm đồng bộ với máy chủ
          currentUser = cachedUser;
          await _tokenStorage.saveToken(token);
          await _tokenStorage.saveUser(cachedUser);
          if (!kIsWeb) {
            await _loadLocalFallbackCache();
          }
          shouldSyncInBackground = true;
        } else {
          // Người dùng nâng cấp từ bản cũ (chỉ có token, chưa có hồ sơ cache)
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
            } else if (!kIsWeb) {
              await _loadLocalFallbackCache();
            }
          } catch (_) {
            if (!kIsWeb) {
              await _loadLocalFallbackCache();
            }
          }
        }
      } else if (!kIsWeb && cachedUser != null) {
        // Phiên ngoại tuyến trên thiết bị khi chưa có token cloud
        await _loadLocalFallbackCache();
      }

      for (final c in categories) {
        expandedNodeKeys.add('cat-${c.id}');
      }
      for (final s in suppliers) {
        expandedNodeKeys.add('sup-${s.id}');
      }
      if (households.isNotEmpty && selectedHouseholdId == null) {
        selectedHouseholdId = households.first.id;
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
    } on ApiException catch (e) {
      if (e.statusCode == 401 && isAuthenticated && !_isLoggingOut) {
        sessionNotice = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
        await logout();
      }
      // Lỗi mạng / server cold-start (408, 502, 503, 0): giữ nguyên phiên đăng nhập!
    } catch (_) {
      // Giữ nguyên phiên đã lưu khi thiết bị đang ngoại tuyến hoặc mạng chập chờn
    }
  }

  Future<void> _loadLocalFallbackCache() async {
    if (kIsWeb) return;
    try {
      currentUser ??= await _db.getActiveSessionUser();
      if (currentUser == null) return;
      categories = await _db.loadCategories();
      suppliers = await _db.loadSuppliers();
      products = await _db.loadProducts();
      households = await _db.loadHouseholds();
      orders = await _db.loadOrders();
      cashTransactions = await _db.loadCashTransactions();
      final localStore = await _db.loadStoreConfig();
      storeConfig = localStore.copyWith(themeMode: storeConfig.themeMode);
    } catch (_) {}
  }

  Future<void> _clearPersistedSession() async {
    await _tokenStorage.clearToken();
    await _tokenStorage.clearUser();
    await _tokenStorage.clearStoreConfig();
    if (!kIsWeb) {
      try {
        await _db.clearAuthSession();
      } catch (_) {}
    }
  }

  // ==================== AUTHENTICATION & RECOVERY ====================

  String? _recoveryOtp;
  String? _recoveryIdentifier;
  String? _recoveryChannel;
  DateTime? _recoveryOtpExpiry;
  String? _verifiedOtpCode;

  String? get lastRecoveryOtp => _recoveryOtp;
  String? get lastRecoveryChannel => _recoveryChannel;

  Future<String?> registerUser({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required String storeName,
    String recoveryChannel = 'sms',
  }) async {
    try {
      final res = await authApi.register(
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
        storeName: storeName,
        recoveryChannel: recoveryChannel,
      );

      final registeredUser = res['user'] as UserModel;
      final token = res['accessToken'] as String?;

      if (token != null && token.isNotEmpty) {
        apiClient.setAccessToken(token);
        await _tokenStorage.saveToken(token);
      }
      await _tokenStorage.saveUser(registeredUser);
      await _tokenStorage.saveLastIdentifier(phone.trim());
      await _tokenStorage.saveRememberMe(true);
      lastLoginIdentifier = phone.trim();
      rememberMePreference = true;

      if (!kIsWeb) {
        try {
          final hash = SecurityHelper.hashPassword(password);
          final localUser = registeredUser.copyWith(passwordHash: hash);
          await _db.upsertUser(localUser, token: token);
        } catch (_) {}
      }

      currentUser = registeredUser;
      if (storeName.trim().isNotEmpty) {
        await updateStoreConfig(storeConfig.copyWith(storeName: storeName.trim()));
      }
      await refreshData();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      // Trường hợp request trước đó đã tạo xong trên Server nhưng client bị timeout
      if (e.message.contains('đã được sử dụng') ||
          e.message.contains('đã tồn tại') ||
          e.statusCode == 409) {
        try {
          final loginErr = await loginUser(identifier: phone, password: password);
          if (loginErr == null) {
            return null;
          }
        } catch (_) {}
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
      final res = await authApi.login(
        identifier: identifier,
        password: password,
      );

      final loggedInUser = res['user'] as UserModel;
      final token = res['accessToken'] as String?;

      if (token != null && token.isNotEmpty) {
        apiClient.setAccessToken(token);
        if (rememberMe) {
          await _tokenStorage.saveToken(token);
          await _tokenStorage.saveUser(loggedInUser);
        } else {
          await _tokenStorage.clearToken();
          await _tokenStorage.clearUser();
        }
      }
      await _tokenStorage.saveLastIdentifier(identifier.trim());
      await _tokenStorage.saveRememberMe(rememberMe);
      lastLoginIdentifier = identifier.trim();
      rememberMePreference = rememberMe;

      if (!kIsWeb) {
        try {
          final hash = SecurityHelper.hashPassword(password);
          final localUser = loggedInUser.copyWith(passwordHash: hash);
          await _db.upsertUser(localUser, token: rememberMe ? token : null);
        } catch (_) {}
      }

      currentUser = loggedInUser;
      sessionNotice = null;
      await refreshData();

      if (currentUser!.storeName.isNotEmpty &&
          storeConfig.storeName == 'HỘ KINH DOANH CỦA TÔI') {
        await updateStoreConfig(storeConfig.copyWith(storeName: currentUser!.storeName));
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Không thể đăng nhập: $e';
    }
  }

  Future<void> logout() async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;
    try {
      await _clearPersistedSession();
      if (!kIsWeb) {
        try {
          await _db.clearAllData();
        } catch (_) {}
      }
      apiClient.setAccessToken(null);
      currentUser = null;

      // Xóa sạch toàn bộ dữ liệu nghiệp vụ trong RAM để tránh rò rỉ giữa các tài khoản
      categories = [];
      suppliers = [];
      products = [];
      households = [];
      orders = [];
      cashTransactions = [];
      posCart = [];
      staffAccounts = [];
      pendingSyncQueue = [];
      await _tokenStorage.clearPendingSyncQueue();
      _serverFundBalance = null;

      selectedCategoryId = null;
      selectedSupplierId = null;
      selectedHouseholdId = null;
      posCategoryFilter = null;
      expandedNodeKeys.clear();
      storeConfig = StoreConfig(themeMode: storeConfig.themeMode);

      _recoveryOtp = null;
      _recoveryIdentifier = null;
      _recoveryChannel = null;
      _recoveryOtpExpiry = null;
      _verifiedOtpCode = null;
      notifyListeners();
    } finally {
      _isLoggingOut = false;
    }
  }

  Future<Map<String, dynamic>> requestPasswordRecovery({
    required String identifier,
    required String channel,
  }) async {
    try {
      final res = await authApi.sendRecoveryOtp(
        identifier: identifier,
        channel: channel,
      );
      _recoveryOtp = res['simulatedOtp'] as String?;
      _recoveryIdentifier = identifier.trim().toLowerCase();
      _recoveryChannel = channel;
      _recoveryOtpExpiry = DateTime.now().add(const Duration(minutes: 5));

      return {
        'success': true,
        'otp': _recoveryOtp ?? '',
        'destination': (res['target'] as String?) ?? identifier,
        'message': (res['message'] as String?) ?? '',
      };
    } on ApiException catch (e) {
      return {
        'success': false,
        'error': e.message,
      };
    } catch (_) {
      if (kIsWeb) {
        return {
          'success': false,
          'error': 'Không thể kết nối máy chủ để gửi mã khôi phục.',
        };
      }
      try {
        final cleanId = identifier.trim().toLowerCase();
        final user = await _db.findUserByIdentifier(cleanId);
        if (user == null) {
          return {
            'success': false,
            'error': 'Nếu tài khoản tồn tại, mã xác thực sẽ được gửi đến kênh đã chọn.',
          };
        }

        final randomOtp = (100000 + Random.secure().nextInt(900000)).toString();
        _recoveryOtp = randomOtp;
        _recoveryIdentifier = cleanId;
        _recoveryChannel = channel;
        _recoveryOtpExpiry = DateTime.now().add(const Duration(minutes: 5));

        final destination = channel == 'email' ? user.email : user.phone;
        return {
          'success': true,
          'otp': randomOtp,
          'user': user,
          'channel': channel,
          'destination': destination,
        };
      } catch (e) {
        return {
          'success': false,
          'error': 'Lỗi xử lý yêu cầu khôi phục mật khẩu.',
        };
      }
    }
  }

  Future<bool> verifyRecoveryOtp({
    required String identifier,
    required String code,
  }) async {
    try {
      final res = await authApi.verifyRecoveryOtp(
        identifier: identifier,
        code: code,
      );
      if (res['success'] == true) {
        _verifiedOtpCode = code.trim();
        return true;
      }
      return false;
    } on ApiException {
      return false;
    } catch (_) {
      if (_recoveryOtp == null || _recoveryOtpExpiry == null) return false;
      if (DateTime.now().isAfter(_recoveryOtpExpiry!)) return false;
      if (_recoveryIdentifier != identifier.trim().toLowerCase()) return false;
      final matched = _recoveryOtp == code.trim();
      if (matched) _verifiedOtpCode = code.trim();
      return matched;
    }
  }

  Future<bool> resetPassword({
    required String identifier,
    required String newPassword,
    String? code,
  }) async {
    final cleanId = identifier.trim().toLowerCase();
    final otpCode = code?.trim() ?? _verifiedOtpCode ?? _recoveryOtp ?? '';

    try {
      final res = await authApi.resetPassword(
        identifier: cleanId,
        code: otpCode,
        newPassword: newPassword,
      );
      if (res['success'] == true) {
        if (!kIsWeb) {
          try {
            final newHash = SecurityHelper.hashPassword(newPassword);
            await _db.updatePasswordByIdentifier(cleanId, newHash);
          } catch (_) {}
        }
        _recoveryOtp = null;
        _recoveryIdentifier = null;
        _recoveryOtpExpiry = null;
        _verifiedOtpCode = null;
        notifyListeners();
        return true;
      }
      return false;
    } on ApiException {
      return false;
    } catch (_) {
      return false;
    }
  }

  // ==================== COMPUTED KPIs ====================

  int get totalCashBalance {
    if (_serverFundBalance != null) return _serverFundBalance!;
    int cashIn = 0;
    int cashOut = 0;
    for (final tx in cashTransactions) {
      if (tx.flow == 'IN') {
        cashIn += tx.amount;
      } else {
        cashOut += tx.amount;
      }
    }
    return cashIn - cashOut;
  }

  int get totalHouseholdDebt =>
      households.fold(0, (sum, h) => sum + h.currentDebt);

  int get totalContainerOwed =>
      households.fold(0, (sum, h) => sum + h.containerOwed);

  int get totalSupplierPayable =>
      suppliers.fold(0, (sum, s) => sum + s.payableDebt);

  /// Danh sách mặt hàng có số lượng tồn kho dưới 10 (cảnh báo nhập hàng)
  List<ProductModel> get criticalLowStockProducts =>
      products.where((p) => p.stockQty < lowStockAlertThreshold).toList()
        ..sort((a, b) => a.stockQty.compareTo(b.stockQty));

  int get outOfStockCount => products.where((p) => p.stockQty <= 0).length;

  int get totalInventoryCostValue =>
      products.fold(0, (sum, p) => sum + (p.stockQty * p.costPrice).round());

  /// Danh sách mặt hàng sắp hết hạn hoặc đã quá hạn sử dụng (<= 30 ngày)
  List<ProductModel> get expiringSoonProducts =>
      products.where((p) => p.isExpiringSoon).toList()
        ..sort((a, b) => (a.daysUntilExpiry ?? 999).compareTo(b.daysUntilExpiry ?? 999));

  /// Số bản ghi đang chờ đồng bộ lên máy chủ (do lưu lúc mất mạng)
  int get pendingSyncCount => pendingSyncQueue.length;

  /// Ngày hôm qua dạng YYYY-MM-DD
  String get yesterdayIsoDate {
    final y = nowProvider().subtract(const Duration(days: 1));
    return '${y.year.toString().padLeft(4, '0')}-'
        '${y.month.toString().padLeft(2, '0')}-'
        '${y.day.toString().padLeft(2, '0')}';
  }

  /// Sau 6h sáng hằng ngày, báo cáo tổng kết ngày hôm trước sẵn sàng
  bool get isMorningReportReady => nowProvider().hour >= 6;

  /// Có thông báo báo cáo 6h sáng chưa đọc hay không
  bool get hasUnreadMorningReport =>
      isAuthenticated &&
      isMorningReportReady &&
      lastReadMorningReportDate != yesterdayIsoDate;

  DailyReportSummary computeDailySummary(String dateIso) {
    final dayOrders = orders
        .where((o) => o.dateStr.length >= 10 && o.dateStr.substring(0, 10) == dateIso)
        .toList();
    final daySales = dayOrders.where((o) => o.orderType == 'SALE').toList();
    final dayPurchases = dayOrders.where((o) => o.orderType == 'PURCHASE').toList();
    final dayCash = cashTransactions
        .where((c) => c.dateStr.length >= 10 && c.dateStr.substring(0, 10) == dateIso)
        .toList();

    final totalRevenue = daySales.fold<int>(0, (s, o) => s + o.totalAmount);
    final totalCogs = daySales.fold<int>(0, (s, o) => s + o.cogs);
    final grossProfit = totalRevenue - totalCogs;
    final operatingExpense = dayCash
        .where((c) => c.flow == 'OUT' && c.category == 'OPERATING_EXPENSE')
        .fold<int>(0, (s, c) => s + c.amount);
    final netProfit = grossProfit - operatingExpense;
    final newDebtAmount = daySales.fold<int>(0, (s, o) => s + o.debtAmount);
    final debtCollectedAmount = dayCash
        .where((c) => c.flow == 'IN' && c.category == 'DEBT_COLLECTION')
        .fold<int>(0, (s, c) => s + c.amount);
    final cashIn = dayCash
        .where((c) => c.flow == 'IN' && c.method != 'BANK')
        .fold<int>(0, (s, c) => s + c.amount);
    final bankIn = dayCash
        .where((c) => c.flow == 'IN' && c.method == 'BANK')
        .fold<int>(0, (s, c) => s + c.amount);
    final cashOut = dayCash
        .where((c) => c.flow == 'OUT')
        .fold<int>(0, (s, c) => s + c.amount);

    return DailyReportSummary(
      dateIso: dateIso,
      saleOrderCount: daySales.length,
      purchaseOrderCount: dayPurchases.length,
      totalRevenue: totalRevenue,
      totalCogs: totalCogs,
      grossProfit: grossProfit,
      operatingExpense: operatingExpense,
      netProfit: netProfit,
      newDebtAmount: newDebtAmount,
      debtCollectedAmount: debtCollectedAmount,
      cashIn: cashIn,
      bankIn: bankIn,
      cashOut: cashOut,
      totalCurrentHouseholdDebt: totalHouseholdDebt,
    );
  }

  DailyReportSummary get yesterdayMorningReport => computeDailySummary(yesterdayIsoDate);

  DailyReportSummary get todayCashDrawerSummary =>
      computeDailySummary(AppFormatters.todayIsoDate());

  Future<void> markMorningReportRead() async {
    lastReadMorningReportDate = yesterdayIsoDate;
    await _tokenStorage.saveLastReadMorningReportDate(yesterdayIsoDate);
    notifyListeners();
  }

  Future<void> openYesterdayMorningReport() async {
    reportGranularity = 'DAY';
    reportAnchorDate = yesterdayIsoDate;
    lastReadMorningReportDate = yesterdayIsoDate;
    await _tokenStorage.saveLastReadMorningReportDate(yesterdayIsoDate);
    notifyListeners();
  }

  bool _isNetworkOrServerOfflineError(ApiException e) {
    return e.statusCode == 0 || e.statusCode == 408 || e.statusCode >= 502;
  }

  Future<void> _enqueuePendingSync({
    required String type,
    required String summary,
    required Map<String, dynamic> payload,
  }) async {
    pendingSyncQueue.add({
      'id': '${DateTime.now().millisecondsSinceEpoch}_${pendingSyncQueue.length}',
      'type': type,
      'summary': summary,
      'createdAt': DateTime.now().toIso8601String(),
      'payload': payload,
    });
    await _tokenStorage.savePendingSyncQueue(pendingSyncQueue);
    notifyListeners();
  }

  /// Đồng bộ toàn bộ bản ghi đang chờ lên máy chủ khi người dùng bấm "Đồng bộ ngay"
  Future<({int synced, int failed, String? error})> syncPendingQueue() async {
    if (isSyncingPending || pendingSyncQueue.isEmpty) {
      return (synced: 0, failed: 0, error: null);
    }
    isSyncingPending = true;
    notifyListeners();

    int synced = 0;
    int failed = 0;
    String? lastErr;
    final remaining = <Map<String, dynamic>>[];

    try {
      for (final item in List<Map<String, dynamic>>.from(pendingSyncQueue)) {
        final type = item['type'] as String? ?? '';
        final payload = Map<String, dynamic>.from(item['payload'] as Map? ?? {});
        try {
          if (type == 'ORDER_CHECKOUT') {
            final rawItems = (payload['items'] as List? ?? [])
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList();
            await orderApi.checkout(
              orderType: payload['orderType'] as String? ?? 'SALE',
              items: rawItems,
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
            synced++;
          } else if (type == 'SUPPLIER_DEBT_PAY') {
            await catalogApi.paySupplierDebt(
              (payload['supplierId'] as num).toInt(),
              amount: (payload['amount'] as num).toInt(),
              note: payload['note'] as String? ?? '',
              paymentMethod: payload['paymentMethod'] as String? ?? 'CASH',
            );
            synced++;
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
            synced++;
          }
        } on ApiException catch (e) {
          failed++;
          lastErr = e.message;
          remaining.add(item);
        } catch (e) {
          failed++;
          lastErr = e.toString();
          remaining.add(item);
        }
      }

      pendingSyncQueue = remaining;
      await _tokenStorage.savePendingSyncQueue(pendingSyncQueue);
      if (synced > 0) {
        await refreshData();
      }
    } finally {
      isSyncingPending = false;
      notifyListeners();
    }

    return (synced: synced, failed: failed, error: lastErr);
  }

  /// Tổng số thông báo chưa đọc (tồn < 10 + sắp hết HSD + giá thị trường + báo cáo 6h sáng + chưa đồng bộ)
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

  Future<String?> cancelOrder(int orderId) async {
    try {
      await orderApi.cancelOrder(orderId);
      await refreshData();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi hủy đơn hàng: $e';
    }
  }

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
      final created = await authApi.createStaff(
        fullName: fullName,
        phone: phone,
        password: password,
      );
      staffAccounts.insert(0, created);
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi tạo tài khoản nhân viên: $e';
    }
  }

  Future<String?> deleteStaffAccount(int staffId) async {
    try {
      await authApi.deleteStaff(staffId);
      staffAccounts.removeWhere((s) => s.id == staffId);
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi thu hồi tài khoản nhân viên: $e';
    }
  }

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

    final result = await locationService.detectUserLocation(
      requestPermission: requestPermission,
    );
    locationPermissionGranted = result.granted;
    if (result.granted) {
      userRegion = result.region;
      userProvince = result.province;
      locationErrorMessage = null;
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
        (region == 'NORTH'
            ? 'Hà Nội'
            : region == 'CENTRAL'
                ? 'Đà Nẵng'
                : region == 'HIGHLANDS'
                    ? 'Đắk Lắk'
                    : 'TP. Hồ Chí Minh');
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
      final feed = await marketPriceApi.getDailyPrices(
        region: userRegion,
        province: userProvince,
      );
      if (marketPriceFeed?.updatedDate != feed.updatedDate ||
          marketPriceFeed?.region != feed.region) {
        marketAlertRead = false;
      }
      marketPriceFeed = feed;
    } on ApiException catch (e) {
      marketPriceErrorMessage = e.message;
    } catch (e) {
      marketPriceErrorMessage = 'Không thể tải giá thị trường lúc này: $e';
    } finally {
      isLoadingMarketPrices = false;
      notifyListeners();
    }
  }

  // ==================== TREE & FILTER HELPERS ====================

  int getRootCategoryId(int catId) {
    CategoryNode? curr = categories.where((c) => c.id == catId).firstOrNull;
    int guard = 0;
    while (curr != null && curr.parentId != null && guard < 20) {
      final parent = categories.where((c) => c.id == curr!.parentId).firstOrNull;
      if (parent == null) break;
      curr = parent;
      guard++;
    }
    return curr?.id ?? catId;
  }

  List<int> getCategorySubtreeIds(int? rootId) {
    if (rootId == null) return [];
    final result = <int>[];
    final queue = <int>[rootId];
    while (queue.isNotEmpty) {
      final curr = queue.removeAt(0);
      if (!result.contains(curr)) {
        result.add(curr);
        final children = categories.where((c) => c.parentId == curr).map((c) => c.id);
        queue.addAll(children);
      }
    }
    return result;
  }

  String getCategoryDepthLabel(CategoryNode cat) {
    int depth = 0;
    CategoryNode? curr = cat;
    int guard = 0;
    while (curr?.parentId != null && guard < 10) {
      depth++;
      curr = categories.where((c) => c.id == curr!.parentId).firstOrNull;
      guard++;
    }
    return '${'— ' * depth}${cat.icon} ${cat.name}';
  }

  void toggleNodeExpand(String key) {
    if (expandedNodeKeys.contains(key)) {
      expandedNodeKeys.remove(key);
    } else {
      expandedNodeKeys.add(key);
    }
    notifyListeners();
  }

  void selectTreeFilter({int? categoryId, int? supplierId}) {
    selectedCategoryId = categoryId;
    selectedSupplierId = supplierId;
    notifyListeners();
  }

  void setTreeMode(String mode) {
    treeMode = mode;
    // Xóa bộ lọc cũ không tương thích khi chuyển chế độ xem cây
    selectedCategoryId = null;
    selectedSupplierId = null;
    notifyListeners();
  }

  void setPosCategoryFilter(int? catId) {
    posCategoryFilter = catId;
    notifyListeners();
  }

  void setReportGranularity(String gran) {
    reportGranularity = gran;
    notifyListeners();
  }

  void setReportAnchorDate(String isoDate) {
    reportAnchorDate = isoDate;
    notifyListeners();
  }

  // ==================== THEME & STORE SETTINGS ====================

  ThemeMode get themeMode {
    switch (storeConfig.themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    String modeStr = 'system';
    if (mode == ThemeMode.light) modeStr = 'light';
    if (mode == ThemeMode.dark) modeStr = 'dark';

    await _tokenStorage.saveThemeMode(modeStr);
    final updated = storeConfig.copyWith(themeMode: modeStr);
    await updateStoreConfig(updated);
  }

  Future<void> toggleThemeMode() async {
    if (themeMode == ThemeMode.system) {
      await setThemeMode(ThemeMode.light);
    } else if (themeMode == ThemeMode.light) {
      await setThemeMode(ThemeMode.dark);
    } else {
      await setThemeMode(ThemeMode.system);
    }
  }

  Future<String?> updateStoreConfig(StoreConfig newConfig) async {
    storeConfig = newConfig;
    await _tokenStorage.saveThemeMode(newConfig.themeMode);
    String? err;
    if (isAuthenticated) {
      try {
        final updated = await settingsApi.updateSettings(newConfig);
        storeConfig = updated;
      } on ApiException catch (e) {
        err = e.message;
      } catch (_) {}
    }
    if (!kIsWeb) {
      try {
        await _db.saveStoreConfig(storeConfig);
      } catch (_) {}
    }
    notifyListeners();
    return err;
  }

  // ==================== CATEGORY CRUD (ONLINE-FIRST) ====================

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
        if (!kIsWeb) {
          try {
            await _db.upsertCategory(updated);
          } catch (_) {}
        }
      } else {
        final created = await catalogApi.createCategory(
          name: name,
          icon: icon,
          parentId: parentId,
        );
        categories.add(created);
        expandedNodeKeys.add('cat-${created.id}');
        if (parentId != null) expandedNodeKeys.add('cat-$parentId');
        if (!kIsWeb) {
          try {
            await _db.upsertCategory(created);
          } catch (_) {}
        }
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi lưu danh mục: $e';
    }
  }

  Future<String?> deleteCategory(int categoryId) async {
    try {
      await catalogApi.deleteCategory(categoryId);
      final subtreeIds = getCategorySubtreeIds(categoryId);
      categories.removeWhere((c) => subtreeIds.contains(c.id));
      products.removeWhere((p) => subtreeIds.contains(p.categoryId));
      for (int i = 0; i < suppliers.length; i++) {
        suppliers[i] = suppliers[i].copyWith(
          categoryIds: suppliers[i]
              .categoryIds
              .where((cid) => !subtreeIds.contains(cid))
              .toList(),
        );
      }
      if (selectedCategoryId != null && subtreeIds.contains(selectedCategoryId)) {
        selectedCategoryId = null;
      }
      if (!kIsWeb) {
        try {
          await _db.deleteCategorySubtree(subtreeIds);
        } catch (_) {}
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Không thể xóa danh mục: $e';
    }
  }

  // ==================== SUPPLIER CRUD (ONLINE-FIRST) ====================

  Future<String?> saveSupplier({
    int? editId,
    required String name,
    required String phone,
    required String address,
    required int payableDebt,
    required List<int> categoryIds,
  }) async {
    try {
      if (editId != null) {
        final updated = await catalogApi.updateSupplier(
          editId,
          name: name,
          phone: phone,
          address: address,
          payableDebt: payableDebt,
          categoryIds: categoryIds,
        );
        final idx = suppliers.indexWhere((s) => s.id == editId);
        if (idx != -1) suppliers[idx] = updated;
        if (!kIsWeb) {
          try {
            await _db.upsertSupplier(updated);
          } catch (_) {}
        }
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
        if (!kIsWeb) {
          try {
            await _db.upsertSupplier(created);
          } catch (_) {}
        }
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi lưu nhà cung cấp: $e';
    }
  }

  Future<String?> deleteSupplier(int supplierId) async {
    try {
      await catalogApi.deleteSupplier(supplierId);
      suppliers.removeWhere((s) => s.id == supplierId);
      if (selectedSupplierId == supplierId) selectedSupplierId = null;
      // Gỡ liên kết nhà cung cấp đã xóa trên các sản phẩm trong RAM
      for (int i = 0; i < products.length; i++) {
        final p = products[i];
        if (p.primarySupplierId == supplierId || p.supplierIds.contains(supplierId)) {
          products[i] = p.copyWith(
            primarySupplierId: p.primarySupplierId == supplierId ? 0 : p.primarySupplierId,
            supplierIds: p.supplierIds.where((id) => id != supplierId).toList(),
          );
        }
      }
      if (!kIsWeb) {
        try {
          await _db.deleteSupplier(supplierId);
        } catch (_) {}
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Không thể xóa nhà cung cấp: $e';
    }
  }

  // ==================== PRODUCT CRUD (ONLINE-FIRST) ====================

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
    String? imagePath,
    String? expiryDate,
  }) async {
    try {
      int resolvedCatId = categoryId;
      if (resolvedCatId <= 0 || !categories.any((c) => c.id == resolvedCatId)) {
        if (categories.isNotEmpty) {
          resolvedCatId = categories.first.id;
        } else {
          // Tạo danh mục mặc định trên server trước để đảm bảo khóa ngoại hợp lệ
          final autoCat = await catalogApi.createCategory(
            name: 'Danh mục chung',
            icon: '📦',
          );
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
        imagePath: imagePath,
        expiryDate: (expiryDate == null || expiryDate.trim().isEmpty) ? null : expiryDate.trim(),
      );

      ProductModel saved;
      if (editId != null) {
        saved = await productApi.updateProduct(editId, model);
        final idx = products.indexWhere((p) => p.id == editId);
        if (idx != -1) {
          products[idx] = saved;
        } else {
          products.insert(0, saved);
        }
      } else {
        saved = await productApi.createProduct(model);
        products.insert(0, saved);

        // Nếu bộ lọc cây hiện tại sẽ ẩn mất sản phẩm vừa tạo, tự động bỏ lọc để người dùng thấy ngay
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

      // Đồng bộ liên kết danh mục của NCC trong RAM
      for (int i = 0; i < suppliers.length; i++) {
        if (mergedSups.contains(suppliers[i].id) &&
            !suppliers[i].categoryIds.contains(resolvedCatId)) {
          suppliers[i] = suppliers[i].copyWith(
            categoryIds: [...suppliers[i].categoryIds, resolvedCatId],
          );
        }
      }

      if (!kIsWeb) {
        try {
          await _db.upsertProduct(saved);
        } catch (_) {}
      }

      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi lưu mặt hàng: $e';
    }
  }

  Future<String?> deleteProduct(int productId) async {
    try {
      await productApi.deleteProduct(productId);
      products.removeWhere((p) => p.id == productId);
      posCart.removeWhere((item) => item.product.id == productId);
      if (!kIsWeb) {
        try {
          await _db.deleteProduct(productId);
        } catch (_) {}
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Không thể xóa mặt hàng: $e';
    }
  }

  // ==================== POS OPERATIONS ====================

  void setPosOrderType(String type) {
    posOrderType = type;
    posCart = posCart.map((item) {
      final p = item.product;
      final price = _resolveUnitPrice(p, item.usePackUnit, type);
      return item.copyWith(customUnitPrice: price);
    }).toList();
    notifyListeners();
  }

  int _resolveUnitPrice(ProductModel p, bool usePack, String orderType) {
    if (orderType == 'SALE') {
      if (usePack) {
        return p.packPrice > 0 ? p.packPrice : (p.retailPrice * p.packRate).round();
      }
      return p.retailPrice;
    } else {
      return usePack ? (p.costPrice * p.packRate).round() : p.costPrice;
    }
  }

  void addProductToCart(ProductModel product, {bool? forcePackUnit}) {
    final idx = posCart.indexWhere((c) => c.product.id == product.id);
    if (idx != -1) {
      posCart[idx] = posCart[idx].copyWith(qty: posCart[idx].qty + 1);
    } else {
      final usePack = forcePackUnit ?? false;
      final effectiveUsePack = usePack && product.hasPackUnit;
      final price = _resolveUnitPrice(product, effectiveUsePack, posOrderType);
      posCart.add(CartItemModel(
        product: product,
        usePackUnit: effectiveUsePack,
        qty: 1,
        customUnitPrice: price,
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
    int nextPrice = customUnitPrice ?? curr.customUnitPrice;
    if (usePackUnit != null && usePackUnit != curr.usePackUnit) {
      nextPrice = _resolveUnitPrice(curr.product, usePackUnit, posOrderType);
    }
    posCart[index] = curr.copyWith(
      usePackUnit: usePackUnit,
      qty: qty,
      customUnitPrice: nextPrice,
    );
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

    final isSale = posOrderType == 'SALE';
    final clampedDiscount = discount.clamp(0, posSubtotal);
    final finalTotal = max(0, posSubtotal - clampedDiscount);
    final paid = paidAmount.clamp(0, finalTotal);

    try {
      final itemsPayload = posCart
          .map((item) => {
                'productId': item.product.id,
                'quantity': item.qty,
                'isPack': item.usePackUnit,
                'price': item.customUnitPrice,
              })
          .toList();

      await orderApi.checkout(
        orderType: posOrderType,
        items: itemsPayload,
        discount: clampedDiscount,
        paidAmount: paid,
        paymentMethod: paymentMethod,
        householdId: isSale ? householdId : null,
        buyerMemberName: isSale ? buyerMemberName : null,
        supplierId: isSale ? null : supplierId,
        containerOwedDelta: isSale ? containerOwedDelta : 0,
        note: note,
        dateStr: dateStr,
      );

      lastOfflineQueuedNotice = null;
      posCart.clear();
      // Đồng bộ lại toàn bộ tồn kho, công nợ, đơn hàng, dòng tiền chuẩn từ server
      await refreshData();
      if (isSale && householdId != null && householdId > 0) {
        await loadHouseholdLedger(householdId);
      }
      return null;
    } on ApiException catch (e) {
      if (_isNetworkOrServerOfflineError(e)) {
        final itemsPayload = posCart
            .map((item) => {
                  'productId': item.product.id,
                  'quantity': item.qty,
                  'isPack': item.usePackUnit,
                  'price': item.customUnitPrice,
                })
            .toList();
        await _enqueuePendingSync(
          type: 'ORDER_CHECKOUT',
          summary:
              '${isSale ? "Đơn bán" : "Phiếu nhập"} (${AppFormatters.formatVnd(finalTotal)})',
          payload: {
            'orderType': posOrderType,
            'items': itemsPayload,
            'discount': clampedDiscount,
            'paidAmount': paid,
            'paymentMethod': paymentMethod,
            'householdId': isSale ? householdId : null,
            'buyerMemberName': isSale ? buyerMemberName : null,
            'supplierId': isSale ? null : supplierId,
            'containerOwedDelta': isSale ? containerOwedDelta : 0,
            'note': note,
            'dateStr': dateStr,
          },
        );
        posCart.clear();
        lastOfflineQueuedNotice =
            'Mất mạng: Đã lưu tạm đơn (${AppFormatters.formatVnd(finalTotal)}) vào hàng đợi đồng bộ.';
        notifyListeners();
        return null;
      }
      return e.message;
    } catch (e) {
      return 'Lỗi tạo đơn hàng: $e';
    }
  }

  // ==================== HOUSEHOLD CRUD & DEBT COLLECTION ====================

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

  Future<String?> saveHousehold({
    int? editId,
    required String name,
    required String headName,
    required String phone,
    required String address,
    required int creditLimit,
    required int initDebt,
    required int initContainerOwed,
    required List<String> extraMembers,
  }) async {
    final allMembers = <String>['$headName (Chủ hộ)', ...extraMembers];
    final model = HouseholdModel(
      id: editId ?? 0,
      name: name.trim(),
      headName: headName.trim(),
      phone: phone.trim(),
      address: address.trim(),
      creditLimit: creditLimit,
      currentDebt: initDebt,
      containerOwed: initContainerOwed,
      members: allMembers,
    );

    try {
      if (editId != null) {
        final updated = await householdApi.updateHousehold(editId, model);
        final idx = households.indexWhere((h) => h.id == editId);
        if (idx != -1) {
          households[idx] = updated.copyWith(ledger: households[idx].ledger);
          if (!kIsWeb) {
            try {
              await _db.upsertHousehold(households[idx]);
            } catch (_) {}
          }
        }
      } else {
        final created = await householdApi.createHousehold(model);
        households.insert(0, created);
        selectedHouseholdId = created.id;
        await loadHouseholdLedger(created.id);
        if (!kIsWeb) {
          try {
            await _db.upsertHousehold(created);
          } catch (_) {}
        }
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi lưu thông tin hộ gia đình: $e';
    }
  }

  Future<String?> addHouseholdMember(int householdId, String memberName) async {
    final idx = households.indexWhere((h) => h.id == householdId);
    if (idx == -1) return 'Không tìm thấy hộ gia đình.';
    final updatedMembers = [...households[idx].members, memberName.trim()];
    final candidate = households[idx].copyWith(members: updatedMembers);
    try {
      final updated = await householdApi.updateHousehold(householdId, candidate);
      households[idx] = updated.copyWith(ledger: households[idx].ledger);
      if (!kIsWeb) {
        try {
          await _db.upsertHousehold(households[idx]);
        } catch (_) {}
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi thêm thành viên: $e';
    }
  }

  Future<String?> deleteHousehold(int householdId) async {
    try {
      await householdApi.deleteHousehold(householdId);
      households.removeWhere((h) => h.id == householdId);
      if (selectedHouseholdId == householdId) {
        selectedHouseholdId = households.isNotEmpty ? households.first.id : null;
      }
      if (!kIsWeb) {
        try {
          await _db.deleteHousehold(householdId);
        } catch (_) {}
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Không thể xóa hộ gia đình: $e';
    }
  }

  Future<String?> collectHouseholdDebt({
    required int householdId,
    required int amount,
    required int containersReturned,
    required String method,
    required String note,
  }) async {
    final idx = households.indexWhere((h) => h.id == householdId);
    if (idx == -1) return 'Không tìm thấy hộ gia đình.';
    final hh = households[idx];

    if (amount <= 0 && containersReturned <= 0) {
      return 'Vui lòng nhập số tiền thu hoặc số vỏ hoàn trả.';
    }

    try {
      await householdApi.collectDebt(
        householdId,
        amount: amount,
        containersReturned: containersReturned,
        actorName: hh.headName,
        method: method,
        note: note,
      );

      await refreshData();
      await loadHouseholdLedger(householdId);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi ghi nhận thu nợ: $e';
    }
  }

  // ==================== MANUAL CASH & SUPPLIER DEBT ====================

  Future<String?> addManualCashTransaction({
    required String flow,
    required String category,
    required int amount,
    required String method,
    required String note,
    int? supplierId,
  }) async {
    final fullDate = '${AppFormatters.todayIsoDate()} ${AppFormatters.currentTimeHm()}';
    String resolvedNote = note.trim();

    try {
      if (category == 'SUPPLIER_DEBT_PAY' && supplierId != null) {
        final sIdx = suppliers.indexWhere((s) => s.id == supplierId);
        final supName = sIdx != -1 ? suppliers[sIdx].name : 'Nhà cung cấp';
        if (resolvedNote.isEmpty) {
          resolvedNote = 'Trả nợ tiền hàng cho $supName';
        }
        await catalogApi.paySupplierDebt(
          supplierId,
          amount: amount,
          note: resolvedNote,
          paymentMethod: method,
        );
      } else {
        await cashflowApi.createCashTransaction(CashTxModel(
          id: 0,
          dateStr: fullDate,
          flow: flow,
          category: category,
          method: method,
          amount: amount,
          note: resolvedNote.isEmpty
              ? (flow == 'IN' ? 'Phiếu thu bổ sung' : 'Chi phí vận hành cửa hàng')
              : resolvedNote,
        ));
      }

      lastOfflineQueuedNotice = null;
      await refreshData();
      return null;
    } on ApiException catch (e) {
      if (_isNetworkOrServerOfflineError(e)) {
        if (category == 'SUPPLIER_DEBT_PAY' && supplierId != null) {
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
        } else {
          await _enqueuePendingSync(
            type: 'MANUAL_CASH',
            summary:
                '${flow == "IN" ? "Phiếu thu" : "Phiếu chi"} (${AppFormatters.formatVnd(amount)})',
            payload: {
              'dateStr': fullDate,
              'flow': flow,
              'category': category,
              'method': method,
              'amount': amount,
              'note': resolvedNote.isEmpty
                  ? (flow == 'IN' ? 'Phiếu thu bổ sung' : 'Chi phí vận hành cửa hàng')
                  : resolvedNote,
            },
          );
        }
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
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Lỗi điều chỉnh tồn kho: $e';
    }
  }

  // ==================== FULL SYNC FROM SERVER ====================

  Future<String?> refreshData() async {
    if (!isAuthenticated) return null;
    isRefreshing = true;
    notifyListeners();
    String? firstError;

    try {
      // Bảo toàn ledger đã tải của các hộ trong RAM trước khi cập nhật danh sách hộ
      final existingLedgers = {
        for (final h in households)
          if (h.ledger.isNotEmpty) h.id: h.ledger,
      };

      await Future.wait([
        catalogApi.getCategories().then((v) {
          categories = v;
        }).catchError((e) {
          firstError ??= e is ApiException ? e.message : e.toString();
        }),
        catalogApi.getSuppliers().then((v) {
          suppliers = v;
        }).catchError((e) {
          firstError ??= e is ApiException ? e.message : e.toString();
        }),
        productApi.getProducts(limit: 200).then((v) {
          products = v;
        }).catchError((e) {
          firstError ??= e is ApiException ? e.message : e.toString();
        }),
        householdApi.getHouseholds().then((v) {
          households = v
              .map((h) => existingLedgers.containsKey(h.id)
                  ? h.copyWith(ledger: existingLedgers[h.id])
                  : h)
              .toList();
        }).catchError((e) {
          firstError ??= e is ApiException ? e.message : e.toString();
        }),
        orderApi.getOrders(limit: 200).then((v) {
          orders = v;
        }).catchError((e) {
          firstError ??= e is ApiException ? e.message : e.toString();
        }),
        cashflowApi.getCashTransactions(limit: 200).then((v) {
          cashTransactions = v;
        }).catchError((e) {
          firstError ??= e is ApiException ? e.message : e.toString();
        }),
        cashflowApi.getFundBalance().then((v) {
          final bal = v['totalBalance'] ?? v['balance'] ?? v['currentBalance'];
          if (bal is num) {
            _serverFundBalance = bal.toInt();
          }
        }).catchError((_) {}),
        settingsApi.getSettings().then((v) {
          final merged = v.copyWith(themeMode: storeConfig.themeMode);
          storeConfig = merged;
          _tokenStorage.saveStoreConfig(merged);
        }).catchError((_) {}),
      ]);

      if (selectedHouseholdId != null &&
          !households.any((h) => h.id == selectedHouseholdId)) {
        selectedHouseholdId = households.isNotEmpty ? households.first.id : null;
      } else if (selectedHouseholdId == null && households.isNotEmpty) {
        selectedHouseholdId = households.first.id;
      }

      if (selectedCategoryId != null &&
          !categories.any((c) => c.id == selectedCategoryId)) {
        selectedCategoryId = null;
      }
      if (selectedSupplierId != null &&
          !suppliers.any((s) => s.id == selectedSupplierId)) {
        selectedSupplierId = null;
      }
    } finally {
      isRefreshing = false;
      notifyListeners();
    }
    return firstError;
  }

  Future<void> resetAllToBlank() async {
    categories.clear();
    suppliers.clear();
    products.clear();
    households.clear();
    posCart.clear();
    orders.clear();
    cashTransactions.clear();
    _serverFundBalance = null;
    selectedCategoryId = null;
    selectedSupplierId = null;
    selectedHouseholdId = null;
    if (!kIsWeb) {
      try {
        await _db.clearAllData();
      } catch (_) {}
    }
    notifyListeners();
  }
}
