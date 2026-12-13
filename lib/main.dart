import 'package:flutter/material.dart';
import 'core/controllers/business_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/navigation/main_navigation_shell.dart';

// Exports for convenience and backwards compatibility
export 'core/controllers/business_controller.dart';
export 'core/database/app_database.dart';
export 'core/models/models.dart';
export 'core/utils/formatters.dart';
export 'features/auth/screens/login_screen.dart';
export 'features/auth/screens/register_screen.dart';
export 'features/auth/screens/forgot_password_screen.dart';
export 'features/catalog/catalog_screen.dart';
export 'features/household_debt/household_debt_screen.dart';
export 'features/navigation/main_navigation_shell.dart';
export 'features/pos_order/pos_screen.dart';
export 'features/reports_cashflow/reports_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HoKinhDoanhApp());
}

class HoKinhDoanhApp extends StatefulWidget {
  const HoKinhDoanhApp({super.key});

  @override
  State<HoKinhDoanhApp> createState() => _HoKinhDoanhAppState();
}

class _HoKinhDoanhAppState extends State<HoKinhDoanhApp> {
  final BusinessController _controller = BusinessController();
  final _lightTheme = buildAppTheme(Brightness.light);
  final _darkTheme = buildAppTheme(Brightness.dark);

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => MaterialApp(
        title: 'Sổ Tay Hộ Kinh Doanh',
        debugShowCheckedModeBanner: false,
        theme: _lightTheme,
        darkTheme: _darkTheme,
        themeMode: _controller.themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: mq.textScaler.clamp(
                minScaleFactor: _controller.fontScale,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: !_controller.isInitialized
            ? const _AppSplashScreen()
            : _controller.isAuthenticated
                ? MainNavigationShell(controller: _controller)
                : LoginScreen(controller: _controller),
      ),
    );
  }
}

class _AppSplashScreen extends StatelessWidget {
  const _AppSplashScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.primary, const Color(0xFF0F766E)],
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.storefront_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Sổ Tay Hộ Kinh Doanh',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Đang mở cửa hàng của bạn…',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 140,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: const LinearProgressIndicator(
                  minHeight: 4,
                  semanticsLabel: 'Đang mở sổ tay',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
