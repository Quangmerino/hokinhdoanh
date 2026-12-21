class ApiConstants {
  /// Production Live API URL trên Cloud (Render & Neon PostgreSQL)
  static const String liveProductionUrl = 'https://hokinhdoanh-api.onrender.com/api';

  /// Có thể truyền khi build: --dart-define=API_URL=https://...
  static const String _envApiUrl = String.fromEnvironment('API_URL', defaultValue: '');

  static String get baseUrl => _envApiUrl.isNotEmpty ? _envApiUrl : liveProductionUrl;

  // Auth
  static const String registerSendOtp = '/auth/register/send-otp';
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String staff = '/auth/staff';
  static const String sendRecoveryOtp = '/auth/recovery/send-otp';
  static const String verifyRecoveryOtp = '/auth/recovery/verify-otp';
  static const String resetPassword = '/auth/recovery/reset-password';

  // Catalog & Inventory
  static const String categories = '/categories';
  static const String suppliers = '/suppliers';
  static const String products = '/products';

  // Households & Debt
  static const String households = '/households';

  // Orders & POS
  static const String orders = '/orders';
  static const String checkout = '/orders/checkout';

  // Cashflow & Reports
  static const String cashflow = '/cashflow';
  static const String closeDrawer = '/cashflow/close-drawer';
  static const String reportsSummary = '/reports/summary';

  // Store Settings
  static const String settings = '/settings';

  // Daily Regional Market Prices
  static const String marketPrices = '/market-prices';
}
