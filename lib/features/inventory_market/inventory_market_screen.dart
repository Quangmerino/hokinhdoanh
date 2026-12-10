import 'package:flutter/material.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/models/models.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/formatters.dart';

class InventoryMarketScreen extends StatefulWidget {
  final BusinessController controller;
  final int initialSubTab; // 0 = Tồn kho trực quan, 1 = Giá thị trường

  const InventoryMarketScreen({
    super.key,
    required this.controller,
    this.initialSubTab = 0,
  });

  @override
  State<InventoryMarketScreen> createState() => _InventoryMarketScreenState();
}

class _InventoryMarketScreenState extends State<InventoryMarketScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  late int _subTab;
  String _searchQuery = '';
  String _stockFilter = 'ALL'; // 'ALL', 'LOW_10', 'OUT', 'SAFE'
  String _marketCategoryFilter = 'ALL';

  BusinessController get ctrl => widget.controller;

  @override
  void initState() {
    super.initState();
    _subTab = widget.initialSubTab;
    if (ctrl.marketPriceFeed == null && !ctrl.isLoadingMarketPrices) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ctrl.loadMarketPrices();
      });
    }
  }

  @override
  void didUpdateWidget(covariant InventoryMarketScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSubTab != widget.initialSubTab) {
      _subTab = widget.initialSubTab;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showQuickAdjustStockDialog(ProductModel p, String defaultOp) async {
    final qtyCtrl = TextEditingController(text: defaultOp == 'SET' ? p.stockQty.toString() : '10');
    final noteCtrl = TextEditingController();
    String operation = defaultOp;
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Điều chỉnh kho: ${p.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tồn hiện tại: ${p.formattedStock}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'ADD', label: Text('+ Nhập', style: TextStyle(fontSize: 12))),
                  ButtonSegment(value: 'SUBTRACT', label: Text('- Xuất', style: TextStyle(fontSize: 12))),
                  ButtonSegment(value: 'SET', label: Text('Kiểm kê', style: TextStyle(fontSize: 12))),
                ],
                selected: {operation},
                onSelectionChanged: (v) => setDialogState(() => operation = v.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: operation == 'SET'
                      ? 'Số lượng thực tế (${p.baseUnit})'
                      : 'Số lượng ${operation == 'ADD' ? 'nhập thêm' : 'giảm bớt'} (${p.baseUnit})',
                  border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Lý do / Ghi chú',
                  hintText: 'VD: Nhập bổ sung, kiểm kê cuối ngày...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final q = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
                      if (q < 0 || (operation != 'SET' && q <= 0)) return;
                      setDialogState(() => isSaving = true);
                      final err = await ctrl.adjustProductStock(
                        p.id,
                        operation: operation,
                        quantity: q,
                        reason: operation == 'ADD'
                            ? 'Nhập bổ sung'
                            : (operation == 'SUBTRACT' ? 'Xuất hao hụt' : 'Kiểm kê kho'),
                        note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      setDialogState(() => isSaving = false);
                      Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err ?? 'Đã cập nhật tồn kho cho "${p.name}"!'),
                            backgroundColor: err != null ? Colors.red.shade700 : Colors.teal.shade700,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
              child: Text(isSaving ? 'Đang lưu...' : 'Xác nhận'),
            ),
          ],
        ),
      ),
    );

    qtyCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lowCount = ctrl.criticalLowStockProducts.length;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Sub-tab switcher: Tồn Kho Trực Quan vs Giá Thị Trường
        Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: 0,
                  icon: const Icon(Icons.inventory_2_outlined, size: 17),
                  label: Text(
                    lowCount > 0 ? 'Tồn Kho ($lowCount cảnh báo)' : 'Tồn Kho Trực Quan',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                const ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.trending_up, size: 17),
                  label: Text(
                    'Giá Thị Trường',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              selected: {_subTab},
              onSelectionChanged: (val) {
                setState(() => _subTab = val.first);
                if (val.first == 1) {
                  ctrl.markMarketAlertRead();
                  if (ctrl.marketPriceFeed == null && !ctrl.isLoadingMarketPrices) {
                    ctrl.loadMarketPrices();
                  }
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (_subTab == 0) _buildInventoryTab(context, isDark) else _buildMarketPriceTab(context, isDark),
      ],
    );
  }

  Widget _buildInventoryTab(BuildContext context, bool isDark) {
    final width = MediaQuery.sizeOf(context).width;
    final lowProducts = ctrl.criticalLowStockProducts;
    final expiringProducts = ctrl.expiringSoonProducts;

    final filtered = ctrl.products.where((p) {
      if (_stockFilter == 'LOW_10' && p.stockQty >= BusinessController.lowStockAlertThreshold) {
        return false;
      }
      if (_stockFilter == 'OUT' && p.stockQty > 0) return false;
      if (_stockFilter == 'EXPIRING' && !p.isExpiringSoon) return false;
      if (_stockFilter == 'SAFE' && p.stockQty < BusinessController.lowStockAlertThreshold) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!p.name.toLowerCase().contains(q) && !p.sku.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList()
      ..sort((a, b) => a.stockQty.compareTo(b.stockQty));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cảnh báo nổi bật khi có mặt hàng tồn kho < 10
        if (lowProducts.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? Colors.red.shade900.withValues(alpha: 0.35) : Colors.red.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.red.shade400),
            ),
            child: Row(
              children: [
                Icon(Icons.notifications_active, color: isDark ? Colors.redAccent : Colors.red.shade700),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '⚠️ Cảnh báo tồn kho thấp (< 10): ${lowProducts.length} mặt hàng!',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: isDark ? Colors.redAccent : Colors.red.shade800,
                        ),
                      ),
                      Text(
                        'Cần nhập thêm: ${lowProducts.take(3).map((e) => "${e.name} (${e.stockQty})").join(", ")}${lowProducts.length > 3 ? "..." : ""}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _stockFilter = 'LOW_10'),
                  child: const Text('Lọc xem', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 4 KPI Cards trực quan
        GridView.count(
          crossAxisCount: width >= 840 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: width >= 840 ? 2.1 : 1.75,
          children: [
            _buildKpiCard(
              context,
              'Tổng Mặt Hàng',
              '${ctrl.products.length} SP',
              Icons.inventory_2_outlined,
              isDark ? Colors.tealAccent : Colors.teal.shade800,
            ),
            _buildKpiCard(
              context,
              'Giá Trị Tồn Kho',
              ctrl.isOwner ? AppFormatters.formatCompact(ctrl.totalInventoryCostValue) : 'Ẩn (Nhân viên)',
              Icons.account_balance_wallet_outlined,
              isDark ? Colors.lightBlueAccent : Colors.blue.shade800,
            ),
            _buildKpiCard(
              context,
              'Cảnh Báo (< 10)',
              '${lowProducts.length} SP',
              Icons.warning_amber_rounded,
              lowProducts.isNotEmpty ? Colors.deepOrange : Colors.green,
            ),
            _buildKpiCard(
              context,
              'Đã Hết Hàng (= 0)',
              '${ctrl.outOfStockCount} SP',
              Icons.error_outline,
              ctrl.outOfStockCount > 0 ? Colors.red : Colors.green,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Thanh tìm kiếm & bộ lọc trạng thái tồn kho
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 42,
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Tìm mặt hàng theo tên hoặc mã SKU...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('Tất cả (${ctrl.products.length})', style: const TextStyle(fontSize: 11)),
                      selected: _stockFilter == 'ALL',
                      onSelected: (_) => setState(() => _stockFilter = 'ALL'),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('⚠️ Dưới 10 (${lowProducts.length})', style: const TextStyle(fontSize: 11)),
                      selected: _stockFilter == 'LOW_10',
                      onSelected: (_) => setState(() => _stockFilter = 'LOW_10'),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('🔴 Hết hàng (${ctrl.outOfStockCount})', style: const TextStyle(fontSize: 11)),
                      selected: _stockFilter == 'OUT',
                      onSelected: (_) => setState(() => _stockFilter = 'OUT'),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('⏰ Sắp hết HSD (${expiringProducts.length})', style: const TextStyle(fontSize: 11)),
                      selected: _stockFilter == 'EXPIRING',
                      onSelected: (_) => setState(() => _stockFilter = 'EXPIRING'),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '🟢 An toàn (${ctrl.products.length - lowProducts.length})',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _stockFilter == 'SAFE',
                      onSelected: (_) => setState(() => _stockFilter = 'SAFE'),
                    ),
                  ],
                ),
                const Divider(height: 20),

                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('Không có mặt hàng nào phù hợp với bộ lọc.')),
                  )
                else
                  ...filtered.map((p) => _buildStockProgressItem(context, p, isDark)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStockProgressItem(BuildContext context, ProductModel p, bool isDark) {
    final isOut = p.stockQty <= 0;
    final isLow = p.stockQty > 0 && p.stockQty < BusinessController.lowStockAlertThreshold;
    final statusColor = isOut
        ? Colors.red
        : (isLow ? Colors.orange.shade800 : Colors.green.shade700);
    final statusLabel = isOut ? 'HẾT HÀNG' : (isLow ? 'CÒN DƯỚI 10' : 'AN TOÀN');
    // Thanh tiến độ trực quan: chuẩn 30 đơn vị là đầy thanh (100%)
    final progress = (p.stockQty / 30.0).clamp(0.0, 1.0);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOut
            ? (isDark ? Colors.red.shade900.withValues(alpha: 0.22) : Colors.red.shade50)
            : (isLow
                ? (isDark ? Colors.orange.shade900.withValues(alpha: 0.2) : Colors.amber.shade50)
                : (isDark ? const Color(0xFF152238) : Colors.grey.shade50)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOut || isLow
              ? statusColor.withValues(alpha: 0.5)
              : (isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p.name} (${p.sku})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      'Tồn hiện tại: ${p.formattedStock}${ctrl.isOwner ? " • Giá vốn: ${AppFormatters.formatVnd(p.costPrice)}" : ""}',
                      style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black54),
                    ),
                    if (p.expiryDate != null && p.expiryDate!.isNotEmpty)
                      Text(
                        p.isExpired
                            ? '⏰ ĐÃ HẾT HẠN: ${p.expiryDate}'
                            : (p.isExpiringSoon
                                ? '⏰ Sắp hết hạn (${p.daysUntilExpiry} ngày): ${p.expiryDate}'
                                : '📅 HSD: ${p.expiryDate}'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: p.isExpiringSoon ? FontWeight.bold : FontWeight.normal,
                          color: p.isExpired
                              ? Colors.red
                              : (p.isExpiringSoon ? Colors.orange.shade800 : Colors.grey),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: isDark ? Colors.white12 : Colors.grey.shade300,
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _showQuickAdjustStockDialog(p, 'ADD'),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Nhập nhanh', style: TextStyle(fontSize: 11)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _showQuickAdjustStockDialog(p, 'SUBTRACT'),
                icon: const Icon(Icons.remove, size: 15),
                label: const Text('Hao hụt', style: TextStyle(fontSize: 11)),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _showQuickAdjustStockDialog(p, 'SET'),
                icon: const Icon(Icons.fact_check_outlined, size: 15),
                label: const Text('Kiểm kê', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMarketPriceTab(BuildContext context, bool isDark) {
    final feed = ctrl.marketPriceFeed;
    final categories = <String>{
      'ALL',
      ...?feed?.items.map((e) => e.category),
    }.toList();

    final visibleItems = (feed?.items ?? []).where((item) {
      if (_marketCategoryFilter != 'ALL' && item.category != _marketCategoryFilter) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card vị trí GPS & Chọn khu vực
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      ctrl.locationPermissionGranted ? Icons.my_location : Icons.location_on_outlined,
                      color: ctrl.locationPermissionGranted ? Colors.teal : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '📍 Khu vực: ${ctrl.userProvince} (${LocationService.regionDisplayName(ctrl.userRegion)})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            ctrl.locationPermissionGranted
                                ? 'Đã xác định tự động bằng vị trí GPS'
                                : (ctrl.locationErrorMessage ?? 'Chia sẻ vị trí để tự động lấy giá tại tỉnh/thành của bạn'),
                            style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black54),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: ctrl.isDetectingLocation
                          ? null
                          : () => ctrl.detectLocationAndLoadMarketPrices(requestPermission: true),
                      icon: ctrl.isDetectingLocation
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.gps_fixed, size: 16),
                      label: Text(
                        ctrl.locationPermissionGranted ? 'Cập nhật GPS' : 'Chia sẻ vị trí',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: const [
                    ('NORTH', 'Miền Bắc'),
                    ('CENTRAL', 'Miền Trung'),
                    ('SOUTH', 'Miền Nam'),
                    ('HIGHLANDS', 'Tây Nguyên'),
                  ].map((entry) {
                    return ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(entry.$2, style: const TextStyle(fontSize: 11)),
                      selected: ctrl.userRegion == entry.$1,
                      onSelected: (_) => ctrl.selectManualRegion(entry.$1),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (ctrl.isLoadingMarketPrices && feed == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (ctrl.marketPriceErrorMessage != null && feed == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(ctrl.marketPriceErrorMessage!, textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: ctrl.loadMarketPrices,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Thử tải lại'),
                  ),
                ],
              ),
            ),
          )
        else if (feed != null) ...[
          // Banner tóm tắt bản tin & nguồn chính thống
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? Colors.teal.shade900.withValues(alpha: 0.35) : const Color(0xFFE0F2F1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.teal.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.verified_outlined, size: 18, color: isDark ? Colors.tealAccent : const Color(0xFF0F766E)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        feed.summaryHeadline,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: isDark ? Colors.tealAccent : const Color(0xFF0F766E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: feed.sources
                      .map((s) => Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('🏛️ ${s.name}', style: const TextStyle(fontSize: 10)),
                            padding: EdgeInsets.zero,
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Danh sách mặt hàng giá thị trường
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '📈 Bảng Giá Thị Trường (${feed.updatedDate})',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      IconButton(
                        tooltip: 'Làm mới bảng giá',
                        icon: const Icon(Icons.refresh, size: 18),
                        onPressed: ctrl.isLoadingMarketPrices ? null : ctrl.loadMarketPrices,
                      ),
                    ],
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: categories.map((cat) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(cat == 'ALL' ? 'Tất cả' : cat, style: const TextStyle(fontSize: 11)),
                            selected: _marketCategoryFilter == cat,
                            onSelected: (_) => setState(() => _marketCategoryFilter = cat),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const Divider(height: 16),
                  ...visibleItems.map((item) {
                    final isUp = item.trend == 'UP';
                    final isDown = item.trend == 'DOWN';
                    final trendColor = isUp ? Colors.red : (isDown ? Colors.green : Colors.grey);
                    final trendLabel = isUp
                        ? '▲ +${item.changePercent}%'
                        : (isDown ? '▼ ${item.changePercent}%' : '● Ổn định');

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF152238) : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text(
                                  '${item.category} • Nguồn: ${item.sourceName}',
                                  style: TextStyle(fontSize: 11, color: isDark ? Colors.tealAccent : Colors.teal.shade700),
                                ),
                                if (item.note.isNotEmpty)
                                  Text(
                                    item.note,
                                    style: TextStyle(fontSize: 10, color: isDark ? Colors.white60 : Colors.black54),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${AppFormatters.formatVnd(item.avgPrice)}/${item.unit}',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                              ),
                              Text(
                                '${AppFormatters.formatCompact(item.minPrice)} – ${AppFormatters.formatCompact(item.maxPrice)}',
                                style: const TextStyle(fontSize: 10, color: Colors.grey),
                              ),
                              Container(
                                margin: const EdgeInsets.only(top: 3),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: trendColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  trendLabel,
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: trendColor),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildKpiCard(BuildContext context, String label, String value, IconData icon, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF152238) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
