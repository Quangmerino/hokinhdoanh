import 'package:flutter/material.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/utils/formatters.dart';
import '../catalog/catalog_screen.dart';
import '../household_debt/household_debt_screen.dart';
import '../inventory_market/inventory_market_screen.dart';
import '../inventory_market/widgets/notifications_sheet.dart';
import '../pos_order/pos_screen.dart';
import '../reports_cashflow/reports_screen.dart';
import '../auth/widgets/user_profile_dialog.dart';
import 'dialogs/store_settings_dialog.dart';

class MainNavigationShell extends StatefulWidget {
  final BusinessController controller;

  const MainNavigationShell({super.key, required this.controller});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _selectedIndex = 0;
  int _inventorySubTab = 0;

  BusinessController get ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !ctrl.hasPromptedLocation) {
        _promptLocationPermission();
      }
    });
  }

  Future<void> _promptLocationPermission() async {
    ctrl.hasPromptedLocation = true;
    final allow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.location_on, color: Color(0xFF0F766E)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Chia sẻ vị trí nhận Giá Thị Trường',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'Cho phép Sổ Tay Hộ Kinh Doanh sử dụng vị trí khi dùng ứng dụng để tự động xác định tỉnh/thành phố và cập nhật thông báo giá thị trường hàng ngày từ nguồn chính thống (Bộ Công Thương, Sở Công Thương & Chợ đầu mối khu vực).',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Để sau'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.my_location, size: 16),
            label: const Text('Cho phép vị trí'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (allow == true) {
      await ctrl.detectLocationAndLoadMarketPrices(requestPermission: true);
    } else {
      await ctrl.loadMarketPrices();
    }
  }

  Future<void> _handleRefresh() async {
    final err = await ctrl.refreshData();
    await ctrl.loadMarketPrices();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err == null ? 'Đã đồng bộ dữ liệu & giá thị trường mới nhất!' : 'Đồng bộ có cảnh báo: $err'),
        backgroundColor: err == null ? const Color(0xFF0F766E) : Colors.orange.shade800,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        final isWide = width >= 840;
        final lowStockCount = ctrl.criticalLowStockProducts.length;
        final alertCount = ctrl.totalAlertCount;

        final bodyContent = IndexedStack(
          index: _selectedIndex,
          children: [
            CatalogScreen(
              controller: ctrl,
              onSwitchToPos: () => setState(() => _selectedIndex = 1),
            ),
            PosOrderScreen(controller: ctrl),
            InventoryMarketScreen(
              controller: ctrl,
              initialSubTab: _inventorySubTab,
            ),
            HouseholdDebtScreen(controller: ctrl),
            ReportsCashflowScreen(controller: ctrl),
          ],
        );

        Widget inventoryIcon(bool selected) {
          final icon = Icon(selected ? Icons.inventory_2 : Icons.inventory_2_outlined);
          if (lowStockCount > 0) {
            return Badge(
              label: Text('$lowStockCount'),
              child: icon,
            );
          }
          return icon;
        }

        return Scaffold(
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F766E),
            foregroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ctrl.storeConfig.storeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  'Quỹ: ${AppFormatters.formatVnd(ctrl.totalCashBalance)} • Nợ Hộ GĐ: ${AppFormatters.formatVnd(ctrl.totalHouseholdDebt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.tealAccent),
                ),
              ],
            ),
            actions: [
              // Chuông thông báo (Tồn kho < 10 & Giá thị trường hôm nay)
              IconButton(
                tooltip: 'Thông báo tồn kho (< 10) & Giá thị trường',
                onPressed: () => showNotificationsSheet(
                  context,
                  ctrl,
                  onOpenInventoryAlerts: () => setState(() {
                    _inventorySubTab = 0;
                    _selectedIndex = 2;
                  }),
                  onOpenMarketPrices: () => setState(() {
                    _inventorySubTab = 1;
                    _selectedIndex = 2;
                  }),
                ),
                icon: alertCount > 0
                    ? Badge(
                        label: Text('$alertCount'),
                        child: const Icon(Icons.notifications_active_outlined),
                      )
                    : const Icon(Icons.notifications_none),
              ),
              IconButton(
                tooltip: 'Đồng bộ lại dữ liệu từ máy chủ',
                onPressed: ctrl.isRefreshing ? null : _handleRefresh,
                icon: ctrl.isRefreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.sync),
              ),
              PopupMenuButton<ThemeMode>(
                tooltip: 'Chế độ giao diện (Sáng / Tối / Hệ thống)',
                icon: Icon(
                  ctrl.themeMode == ThemeMode.dark
                      ? Icons.dark_mode
                      : (ctrl.themeMode == ThemeMode.light ? Icons.light_mode : Icons.brightness_auto),
                ),
                onSelected: (mode) {
                  ctrl.setThemeMode(mode);
                  final modeName = mode == ThemeMode.system
                      ? 'Theo hệ thống'
                      : (mode == ThemeMode.dark ? 'Chế độ tối' : 'Chế độ sáng');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Đã chuyển giao diện: $modeName'),
                      duration: const Duration(seconds: 2),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: ThemeMode.system,
                    child: Row(
                      children: [
                        const Icon(Icons.brightness_auto, size: 20),
                        const SizedBox(width: 10),
                        const Text('Theo hệ thống'),
                        const Spacer(),
                        if (ctrl.themeMode == ThemeMode.system)
                          const Icon(Icons.check, size: 18, color: Colors.teal),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: ThemeMode.light,
                    child: Row(
                      children: [
                        const Icon(Icons.light_mode, size: 20, color: Colors.orange),
                        const SizedBox(width: 10),
                        const Text('Chế độ sáng'),
                        const Spacer(),
                        if (ctrl.themeMode == ThemeMode.light)
                          const Icon(Icons.check, size: 18, color: Colors.teal),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: ThemeMode.dark,
                    child: Row(
                      children: [
                        const Icon(Icons.dark_mode, size: 20, color: Colors.indigoAccent),
                        const SizedBox(width: 10),
                        const Text('Chế độ tối'),
                        const Spacer(),
                        if (ctrl.themeMode == ThemeMode.dark)
                          const Icon(Icons.check, size: 18, color: Colors.teal),
                      ],
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'Tài khoản & Đăng xuất',
                icon: CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.teal.shade200,
                  child: Text(
                    ctrl.currentUser?.fullName.isNotEmpty == true
                        ? ctrl.currentUser!.fullName[0].toUpperCase()
                        : '👤',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
                  ),
                ),
                onPressed: () => showUserProfileDialog(context, ctrl),
              ),
              IconButton(
                tooltip: 'Cài đặt cửa hàng & VietQR',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => showStoreSettingsDialog(context, ctrl),
              ),
            ],
          ),
          body: isWide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      extended: width >= 1100,
                      onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
                      destinations: [
                        const NavigationRailDestination(
                          icon: Icon(Icons.account_tree_outlined),
                          selectedIcon: Icon(Icons.account_tree),
                          label: Text('Danh mục'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.point_of_sale_outlined),
                          selectedIcon: Icon(Icons.point_of_sale),
                          label: Text('Bán / Nhập'),
                        ),
                        NavigationRailDestination(
                          icon: inventoryIcon(false),
                          selectedIcon: inventoryIcon(true),
                          label: const Text('Kho & Giá TT'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.family_restroom_outlined),
                          selectedIcon: Icon(Icons.family_restroom),
                          label: Text('Sổ nợ Hộ GĐ'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.bar_chart_outlined),
                          selectedIcon: Icon(Icons.bar_chart_rounded),
                          label: Text('Dòng tiền'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    Expanded(child: bodyContent),
                  ],
                )
              : bodyContent,
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
                  destinations: [
                    const NavigationDestination(icon: Icon(Icons.account_tree_outlined), label: 'Danh mục'),
                    const NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'Bán / Nhập'),
                    NavigationDestination(
                      icon: inventoryIcon(false),
                      selectedIcon: inventoryIcon(true),
                      label: 'Kho & Giá',
                    ),
                    const NavigationDestination(icon: Icon(Icons.family_restroom), label: 'Sổ nợ'),
                    const NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'Dòng tiền'),
                  ],
                ),
        );
      },
    );
  }
}
