import 'package:flutter/material.dart';

import '../../core/controllers/business_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../auth/widgets/user_profile_dialog.dart';
import '../catalog/catalog_screen.dart';
import '../household_debt/household_debt_screen.dart';
import '../inventory_market/inventory_market_screen.dart';
import '../inventory_market/widgets/notifications_sheet.dart';
import '../pos_order/pos_screen.dart';
import '../reports_cashflow/reports_screen.dart';
import '../support/support_and_guide_sheet.dart';
import 'dialogs/store_settings_dialog.dart';

class MainNavigationShell extends StatefulWidget {
  final BusinessController controller;

  const MainNavigationShell({super.key, required this.controller});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  // The guide uses the same screen indices, independent of display order.
  static const _destinations = [
    (1, 'Bán hàng', Icons.point_of_sale_outlined, Icons.point_of_sale_rounded),
    (0, 'Danh mục', Icons.grid_view_outlined, Icons.grid_view_rounded),
    (2, 'Kho & giá', Icons.inventory_2_outlined, Icons.inventory_2_rounded),
    (3, 'Sổ nợ', Icons.people_outline_rounded, Icons.people_rounded),
    (4, 'Dòng tiền', Icons.bar_chart_outlined, Icons.bar_chart_rounded),
  ];

  int _screen = 1;
  int _inventoryTab = 0;
  final Set<int> _visited = {1};
  bool _refreshing = false;

  BusinessController get ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          ctrl.isAuthenticated &&
          ctrl.marketPriceFeed == null &&
          !ctrl.isLoadingMarketPrices) {
        ctrl.loadMarketPrices();
      }
    });
  }

  void _open(int screen, {int? inventoryTab}) {
    setState(() {
      _screen = screen;
      _visited.add(screen);
      if (inventoryTab != null) _inventoryTab = inventoryTab;
    });
  }

  void _showGuide(int tab) {
    showSupportAndGuideSheet(
      context,
      ctrl,
      initialTab: tab,
      onNavigateTab: _open,
    );
  }

  Future<void> _refresh() async {
    if (_refreshing || ctrl.isRefreshing) return;
    setState(() => _refreshing = true);
    final error = await ctrl.refreshData();
    if (ctrl.isAuthenticated &&
        _visited.contains(2) &&
        !ctrl.isLoadingMarketPrices) {
      await ctrl.loadMarketPrices();
    }
    if (!mounted) return;
    setState(() => _refreshing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Đã cập nhật dữ liệu cửa hàng')),
    );
  }

  Future<void> _syncPendingOffline() async {
    final result = await ctrl.syncPendingQueue();
    if (!mounted) return;
    if (result.synced > 0 && result.failed == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã đồng bộ thành công ${result.synced} bản ghi lên máy chủ!',
          ),
        ),
      );
    } else if (result.failed > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã đồng bộ ${result.synced} bản ghi, còn ${result.failed} bản ghi chưa gửi được (${result.error ?? "kiểm tra lại mạng"}).',
          ),
        ),
      );
    }
  }

  Future<void> _openMorningReport() async {
    await ctrl.openYesterdayMorningReport();
    if (!mounted) return;
    _open(4);
  }

  Widget _screenAt(int index) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    return switch (index) {
      0 => CatalogScreen(controller: ctrl, onSwitchToPos: () => _open(1)),
      1 => PosOrderScreen(controller: ctrl, onOpenCatalog: () => _open(0)),
      2 => InventoryMarketScreen(
          controller: ctrl,
          initialSubTab: _inventoryTab,
          onSubTabChanged: (value) => setState(() => _inventoryTab = value),
        ),
      3 => HouseholdDebtScreen(controller: ctrl),
      _ => ReportsCashflowScreen(controller: ctrl),
    };
  }

  String _userInitial() {
    final name = ctrl.currentUser?.fullName.trim() ?? '';
    if (name.isEmpty) return 'U';
    final parts = name.split(RegExp(r'\s+'));
    return parts.last.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final semantic = context.appColors;
        final width = MediaQuery.sizeOf(context).width;
        final wide = width >= 840;
        final extended = width >= 1160;
        final selected = _destinations.indexWhere(
          (entry) => entry.$1 == _screen,
        );
        final alertCount = ctrl.totalAlertCount;
        final lowCount = ctrl.criticalLowStockProducts.length;
        final refreshing = _refreshing || ctrl.isRefreshing;

        Widget destinationIcon(int screen, IconData icon) {
          return Badge(
            isLabelVisible: screen == 2 && lowCount > 0,
            backgroundColor: semantic.danger,
            label: Text('$lowCount'),
            child: Icon(icon),
          );
        }

        return Scaffold(
          appBar: AppBar(
            backgroundColor: colors.surface,
            foregroundColor: colors.onSurface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: 68,
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
                    ),
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0D9488).withValues(alpha: 0.22),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ctrl.storeConfig.storeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: refreshing
                                  ? semantic.warning
                                  : semantic.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              refreshing
                                  ? 'Đang đồng bộ…'
                                  : _destinations[selected].$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              if (wide) ...[
                _HeaderBalancePill(
                  label: 'Số dư quỹ',
                  value: ctrl.totalCashBalance,
                  icon: Icons.account_balance_wallet_rounded,
                  accent: semantic.success,
                  bg: semantic.successBg,
                  onTap: () => _open(4),
                ),
                const SizedBox(width: 10),
                _HeaderBalancePill(
                  label: 'Nợ phải thu',
                  value: ctrl.totalHouseholdDebt,
                  icon: Icons.receipt_long_rounded,
                  accent: semantic.warning,
                  bg: semantic.warningBg,
                  onTap: () => _open(3),
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: 'Đồng bộ dữ liệu',
                  onPressed: refreshing ? null : _refresh,
                  icon: Icon(
                    Icons.sync_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              IconButton(
                tooltip: 'Thông báo',
                onPressed: () => showNotificationsSheet(
                  context,
                  ctrl,
                  onOpenInventoryAlerts: () => _open(2, inventoryTab: 0),
                  onOpenMarketPrices: () => _open(2, inventoryTab: 1),
                  onOpenMorningReport: _openMorningReport,
                  onSyncPending: _syncPendingOffline,
                ),
                icon: Badge(
                  isLabelVisible: alertCount > 0,
                  backgroundColor: semantic.danger,
                  label: Text('$alertCount'),
                  child: Icon(
                    Icons.notifications_none_rounded,
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              PopupMenuButton<String>(
                tooltip: 'Tài khoản và cài đặt',
                offset: const Offset(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: semantic.cardBorder),
                ),
                onSelected: (action) {
                  switch (action) {
                    case 'profile':
                      showUserProfileDialog(context, ctrl);
                    case 'settings':
                      showStoreSettingsDialog(context, ctrl);
                    case 'theme':
                      ctrl.toggleThemeMode();
                    case 'refresh':
                      _refresh();
                    case 'guide':
                      _showGuide(0);
                    case 'support':
                      _showGuide(1);
                    case 'install':
                      _showGuide(2);
                  }
                },
                itemBuilder: (context) => [
                  _menuItem(
                    'profile',
                    Icons.person_outline_rounded,
                    'Tài khoản & đăng xuất',
                  ),
                  _menuItem(
                    'settings',
                    Icons.settings_outlined,
                    'Cài đặt cửa hàng & VietQR',
                  ),
                  _menuItem(
                    'theme',
                    Icons.brightness_6_outlined,
                    'Đổi giao diện sáng/tối',
                  ),
                  if (!wide)
                    _menuItem(
                      'refresh',
                      Icons.sync_rounded,
                      'Đồng bộ dữ liệu',
                      enabled: !refreshing,
                    ),
                  const PopupMenuDivider(),
                  _menuItem(
                    'install',
                    Icons.install_mobile_rounded,
                    'Cài ứng dụng',
                  ),
                  _menuItem(
                    'guide',
                    Icons.menu_book_outlined,
                    'Hướng dẫn sử dụng',
                  ),
                  _menuItem(
                    'support',
                    Icons.support_agent_rounded,
                    'Liên hệ hỗ trợ',
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.only(right: 12, left: 4),
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: colors.primaryContainer,
                    child: Text(
                      _userInitial(),
                      style: TextStyle(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(2),
              child: refreshing
                  ? const LinearProgressIndicator(
                      minHeight: 2,
                      semanticsLabel: 'Đang đồng bộ dữ liệu',
                    )
                  : Divider(height: 1, color: semantic.cardBorder),
            ),
          ),
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  backgroundColor: colors.surface,
                  extended: extended,
                  minExtendedWidth: 204,
                  groupAlignment: -0.92,
                  selectedIndex: selected,
                  labelType: extended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  onDestinationSelected: (index) =>
                      _open(_destinations[index].$1),
                  destinations: [
                    for (final (screen, label, icon, selectedIcon)
                        in _destinations)
                      NavigationRailDestination(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        icon: destinationIcon(screen, icon),
                        selectedIcon: destinationIcon(screen, selectedIcon),
                        label: Text(label),
                      ),
                  ],
                ),
              if (wide) VerticalDivider(width: 1, color: semantic.cardBorder),
              Expanded(
                key: const ValueKey('workspace'),
                child: SafeArea(
                  top: false,
                  bottom: wide,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1440),
                      child: Column(
                        children: [
                          if (ctrl.pendingSyncCount > 0)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: semantic.warningBg,
                                border: Border(
                                  bottom: BorderSide(
                                    color: semantic.warning.withValues(alpha: 0.4),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.cloud_off_rounded,
                                    size: 18,
                                    color: semantic.warning,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Có ${ctrl.pendingSyncCount} bản ghi chưa đồng bộ lên máy chủ (mất mạng).',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurface,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 34),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                    ),
                                    onPressed: ctrl.isSyncingPending
                                        ? null
                                        : _syncPendingOffline,
                                    icon: ctrl.isSyncingPending
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.cloud_upload_rounded,
                                            size: 16,
                                          ),
                                    label: Text(
                                      ctrl.isSyncingPending
                                          ? 'Đang đồng bộ…'
                                          : 'Đồng bộ ngay',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (ctrl.hasUnreadMorningReport && _screen != 4)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: semantic.infoBg,
                                border: Border(
                                  bottom: BorderSide(
                                    color: semantic.info.withValues(alpha: 0.35),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.wb_sunny_rounded,
                                    size: 18,
                                    color: semantic.warning,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Báo cáo 6h sáng (${ctrl.yesterdayMorningReport.displayDate}): '
                                      'Doanh thu ${AppFormatters.formatVnd(ctrl.yesterdayMorningReport.totalRevenue)}'
                                      '${ctrl.isOwner ? " · Lãi ròng ${AppFormatters.formatVnd(ctrl.yesterdayMorningReport.netProfit)}" : ""}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurface,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 34),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                    ),
                                    onPressed: _openMorningReport,
                                    child: const Text(
                                      'Xem báo cáo',
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Ẩn thông báo',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                    onPressed: () => ctrl.markMorningReportRead(),
                                  ),
                                ],
                              ),
                            ),
                          Expanded(
                            child: IndexedStack(
                              index: _screen,
                              sizing: StackFit.expand,
                              children: [
                                for (var index = 0;
                                    index < _destinations.length;
                                    index++)
                                  TickerMode(
                                    enabled: index == _screen,
                                    child: _screenAt(index),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: semantic.cardBorder),
                    ),
                  ),
                  child: NavigationBar(
                    height: 68,
                    selectedIndex: selected,
                    onDestinationSelected: (index) =>
                        _open(_destinations[index].$1),
                    destinations: [
                      for (final (screen, label, icon, selectedIcon)
                          in _destinations)
                        NavigationDestination(
                          icon: destinationIcon(screen, icon),
                          selectedIcon: destinationIcon(screen, selectedIcon),
                          label: label,
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  PopupMenuItem<String> _menuItem(
    String key,
    IconData icon,
    String label, {
    bool enabled = true,
  }) {
    return PopupMenuItem(
      value: key,
      enabled: enabled,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderBalancePill extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color accent;
  final Color bg;
  final VoidCallback onTap;

  const _HeaderBalancePill({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.bg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: accent),
            const SizedBox(width: 8),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                Text(
                  AppFormatters.formatVnd(value),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    height: 1.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
