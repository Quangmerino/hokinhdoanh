import 'package:flutter/material.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/modern_ui.dart';
import 'dialogs/category_dialog.dart';
import 'dialogs/pay_supplier_debt_dialog.dart';
import 'dialogs/product_dialog.dart';
import 'dialogs/supplier_dialog.dart';
import 'dialogs/supplier_ledger_dialog.dart';

class CatalogScreen extends StatefulWidget {
  final BusinessController controller;
  final VoidCallback onSwitchToPos;

  const CatalogScreen({
    super.key,
    required this.controller,
    required this.onSwitchToPos,
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _stockFilter = 'ALL'; // 'ALL', 'LOW', 'OUT', 'EXPIRING'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  BusinessController get ctrl => widget.controller;

  Future<void> _confirmDeleteCategory(CategoryNode cat) async {
    final subtreeIds = ctrl.getCategorySubtreeIds(cat.id);
    final prodCount = ctrl.products.where((p) => subtreeIds.contains(p.categoryId)).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa danh mục?'),
        content: Text(
          prodCount > 0
              ? 'Danh mục "${cat.name}" hiện đang có $prodCount mặt hàng thuộc nhánh này. '
                  'Bạn cần chuyển hoặc xóa các mặt hàng trước khi xóa danh mục.'
              : 'Bạn có chắc chắn muốn xóa danh mục "${cat.name}"${subtreeIds.length > 1 ? " và ${subtreeIds.length - 1} danh mục con" : ""}?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          if (prodCount == 0)
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xóa'),
            ),
        ],
      ),
    );
    if (confirmed != true) return;
    final err = await ctrl.deleteCategory(cat.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Đã xóa danh mục "${cat.name}"'),
        backgroundColor: err != null ? Colors.red.shade700 : Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmDeleteSupplier(SupplierModel sup) async {
    final confirmed = await confirmDanger(
      context,
      title: 'Xác nhận xóa Nhà cung cấp?',
      message:
          'Bạn có chắc muốn xóa nhà cung cấp "${sup.name}"?'
          '${sup.payableDebt > 0 ? '\n⚠️ Lưu ý: Hiện vẫn còn công nợ phải trả ${AppFormatters.formatVnd(sup.payableDebt)}.' : ''}',
      confirmLabel: 'Xóa',
    );
    if (!confirmed) return;
    final err = await ctrl.deleteSupplier(sup.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Đã xóa nhà cung cấp "${sup.name}"'),
        backgroundColor: err != null ? Colors.red.shade700 : Colors.indigo.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showQuickStockDialog(ProductModel p) async {
    final qtyCtrl = TextEditingController(text: '10');
    String op = 'ADD';
    bool saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Kiểm kê / Hao hụt: ${p.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tồn hiện tại: ${p.formattedStock}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'ADD', label: Text('+ Nhập')),
                  ButtonSegment(value: 'SUBTRACT', label: Text('- Xuất')),
                  ButtonSegment(value: 'SET', label: Text('Kiểm kê')),
                ],
                selected: {op},
                onSelectionChanged: (v) {
                  setDialogState(() {
                    op = v.first;
                    qtyCtrl.text = op == 'SET' ? p.stockQty.toString() : '10';
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: op == 'SET'
                      ? 'Số lượng thực tế (${p.baseUnit})'
                      : 'Số lượng ${op == 'ADD' ? 'nhập thêm' : 'giảm bớt'} (${p.baseUnit})',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final q = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
                      if (q < 0 || (op != 'SET' && q <= 0)) return;
                      setDialogState(() => saving = true);
                      final err = await ctrl.adjustProductStock(
                        p.id,
                        operation: op,
                        quantity: q,
                        reason: op == 'ADD'
                            ? 'Nhập bổ sung nhanh'
                            : op == 'SUBTRACT'
                                ? 'Xuất hao hụt nhanh'
                                : 'Kiểm kê nhanh',
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err ?? 'Đã cập nhật tồn kho "${p.name}"!'),
                          ),
                        );
                      }
                    },
              child: Text(saving ? 'Đang lưu…' : 'Cập nhật'),
            ),
          ],
        ),
      ),
    );
    qtyCtrl.dispose();
  }

  Future<void> _confirmDeleteProduct(ProductModel p) async {
    final confirmed = await confirmDanger(
      context,
      title: 'Xác nhận xóa mặt hàng?',
      message: 'Bạn có chắc muốn xóa mặt hàng "${p.name}" (${p.sku}) khỏi kho?',
      confirmLabel: 'Xóa',
    );
    if (!confirmed) return;
    final err = await ctrl.deleteProduct(p.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Đã xóa mặt hàng "${p.name}"'),
        backgroundColor: err != null ? Colors.red.shade700 : Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catIds = ctrl.categories.map((c) => c.id).toSet();
    final roots = ctrl.categories
        .where((c) => c.parentId == null || !catIds.contains(c.parentId))
        .toList();
    final subtreeIds = ctrl.selectedCategoryId != null
        ? ctrl.getCategorySubtreeIds(ctrl.selectedCategoryId)
        : null;

    final selectedCat = ctrl.selectedCategoryId != null
        ? ctrl.categories.where((c) => c.id == ctrl.selectedCategoryId).firstOrNull
        : null;
    final selectedSup = ctrl.selectedSupplierId != null
        ? ctrl.suppliers.where((s) => s.id == ctrl.selectedSupplierId).firstOrNull
        : null;

    final filteredSuppliers = ctrl.suppliers.where((s) {
      if (ctrl.selectedSupplierId != null && s.id != ctrl.selectedSupplierId) {
        return false;
      }
      if (subtreeIds != null) {
        return s.categoryIds.any((cid) => subtreeIds.contains(cid));
      }
      return true;
    }).toList();

    final filteredProducts = ctrl.products.where((p) {
      if (subtreeIds != null && !subtreeIds.contains(p.categoryId)) return false;
      if (ctrl.selectedSupplierId != null &&
          p.primarySupplierId != ctrl.selectedSupplierId &&
          !p.supplierIds.contains(ctrl.selectedSupplierId)) {
        return false;
      }
      if (_stockFilter == 'LOW' && !p.isLowStock && !p.isOutOfStock) return false;
      if (_stockFilter == 'OUT' && !p.isOutOfStock) return false;
      if (_stockFilter == 'EXPIRING' && !p.isExpiringSoon) return false;
      if (_searchQuery.isNotEmpty) {
        if (!AppFormatters.matchesSearch(
            '${p.name} ${p.sku} ${p.specNote}', _searchQuery)) {
          return false;
        }
      }
      return true;
    }).toList();

    final hasAnyFilter = selectedCat != null || selectedSup != null || _stockFilter != 'ALL' || _searchQuery.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final pagePad = AppLayout.pagePadding(width);
        final cardPad = AppLayout.cardPadding(width);
        final gap = AppLayout.gap(width);

        final treeAndSuppliersPane = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hierarchical Tree Card
            Card(
              child: Padding(
                padding: cardPad,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            ctrl.treeMode == 'category'
                                ? '🌳 Quản Lý Danh Mục (${ctrl.categories.length})'
                                : '🚚 Quản Lý Nhà Cung Cấp (${ctrl.suppliers.length})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ctrl.selectTreeFilter(categoryId: null, supplierId: null),
                          child: const Text('Xem tất cả'),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (ctrl.treeMode == 'category')
                      roots.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: Text('Chưa có danh mục nào. Hãy bấm "+ Danh mục" để tạo.')),
                            )
                          : Column(
                              children: roots.map((r) => _buildCategoryTreeNode(context, r)).toList(),
                            )
                    else
                      ctrl.suppliers.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: Text('Chưa có Nhà cung cấp nào. Hãy bấm "+ Nhà cung cấp" để tạo.')),
                            )
                          : Column(
                              children: ctrl.suppliers.map((s) => _buildSupplierTreeNode(context, s)).toList(),
                            ),
                  ],
                ),
              ),
            ),
            if (ctrl.treeMode == 'category') ...[
              SizedBox(height: gap),
              // Active Suppliers in Selected Branch
              Card(
                child: Padding(
                  padding: cardPad,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '🚚 Nhà cung cấp thuộc nhánh (${filteredSuppliers.length})',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          TextButton(
                            onPressed: () => showSupplierDialog(context, ctrl),
                            child: const Text('+ Thêm NCC'),
                          ),
                        ],
                      ),
                      if (filteredSuppliers.isEmpty)
                        const Text(
                          'Chưa có nhà cung cấp nào gắn với nhánh này.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        )
                      else
                        ...filteredSuppliers.map((s) => _buildSupplierCard(context, s)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );

        final productsPane = Card(
          child: Padding(
            padding: cardPad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '📦 Danh sách Mặt hàng (${filteredProducts.length}/${ctrl.products.length})',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                    if (selectedCat != null || selectedSup != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => ctrl.selectTreeFilter(categoryId: null, supplierId: null),
                        icon: const Icon(Icons.filter_alt_off, size: 16),
                        label: const Text('Bỏ lọc nhánh', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
                if (selectedCat != null || selectedSup != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (selectedCat != null)
                        InputChip(
                          avatar: Text(selectedCat.icon),
                          label: Text('Danh mục: ${selectedCat.name}', style: const TextStyle(fontSize: 12)),
                          onDeleted: () => ctrl.selectTreeFilter(
                            categoryId: null,
                            supplierId: ctrl.selectedSupplierId,
                          ),
                        ),
                      if (selectedSup != null)
                        InputChip(
                          avatar: const Text('🚚'),
                          label: Text('NCC: ${selectedSup.name}', style: const TextStyle(fontSize: 12)),
                          onDeleted: () => ctrl.selectTreeFilter(
                            categoryId: ctrl.selectedCategoryId,
                            supplierId: null,
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  height: AppLayout.inputHeight,
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Tìm mặt hàng, mã SKU...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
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
                      label: Text('⚠️ Sắp hết (${ctrl.criticalLowStockProducts.length})', style: const TextStyle(fontSize: 11)),
                      selected: _stockFilter == 'LOW',
                      onSelected: (_) => setState(() => _stockFilter = 'LOW'),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('🔴 Hết hàng (${ctrl.outOfStockCount})', style: const TextStyle(fontSize: 11)),
                      selected: _stockFilter == 'OUT',
                      onSelected: (_) => setState(() => _stockFilter = 'OUT'),
                    ),
                    if (ctrl.expiringSoonProducts.isNotEmpty)
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text('⏰ Sắp hết HSD (${ctrl.expiringSoonProducts.length})', style: const TextStyle(fontSize: 11)),
                        selected: _stockFilter == 'EXPIRING',
                        onSelected: (_) => setState(() => _stockFilter = 'EXPIRING'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (filteredProducts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Column(
                        children: [
                          Text(
                            ctrl.products.isEmpty
                                ? 'Chưa có mặt hàng nào. Hãy bấm "+ Mặt hàng" để tự thêm.'
                                : 'Không có mặt hàng nào khớp với bộ lọc hiện tại.',
                            textAlign: TextAlign.center,
                          ),
                          if (hasAnyFilter && ctrl.products.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _stockFilter = 'ALL';
                                });
                                ctrl.selectTreeFilter(categoryId: null, supplierId: null);
                              },
                              icon: const Icon(Icons.clear_all, size: 16),
                              label: Text('Xem tất cả ${ctrl.products.length} mặt hàng'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else
                  ...filteredProducts.map((p) {
                    final cat = ctrl.categories.where((c) => c.id == p.categoryId).firstOrNull;
                    final sup = ctrl.suppliers.where((s) => s.id == p.primarySupplierId).firstOrNull;
                    final isLow = p.stockQty <= p.minStock;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isLow
                            ? (isDark ? const Color(0xFF2E1C05) : Colors.amber.shade50)
                            : (isDark ? const Color(0xFF152238) : Colors.grey.shade50),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isLow
                              ? (isDark ? Colors.amber.shade800 : Colors.amber.shade300)
                              : (isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.teal.shade700,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  cat?.icon ?? '📦',
                                  style: const TextStyle(fontSize: 22),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${p.name} (${p.sku})',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    Text(
                                      '${cat?.name ?? "Chưa phân loại"} • NCC: ${sup?.name ?? "Chưa gán"}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                                      ),
                                    ),
                                    Text(
                                      'Giá bán: ${AppFormatters.formatVnd(p.retailPrice)}/${p.baseUnit}'
                                      '${p.hasPackUnit ? " • ${p.packUnitName}: ${AppFormatters.formatVnd(p.packPrice)}" : ""}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? Colors.tealAccent : Colors.teal.shade800,
                                      ),
                                    ),
                                    Text(
                                      'Tồn kho: ${p.formattedStock}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isLow
                                            ? (isDark ? Colors.redAccent : Colors.red.shade700)
                                            : (isDark ? Colors.white : Colors.black87),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (ctrl.isOwner) ...[
                                    TextButton.icon(
                                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                      onPressed: () => showProductDialog(context, ctrl, editProduct: p),
                                      icon: const Icon(Icons.edit, size: 16),
                                      label: const Text('Sửa'),
                                    ),
                                    const SizedBox(width: 4),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                      onPressed: () => _confirmDeleteProduct(p),
                                      icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                                      label: const Text('Xóa', style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ],
                              ),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (ctrl.isOwner) ...[
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 38),
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                      ),
                                      onPressed: () => _showQuickStockDialog(p),
                                      icon: const Icon(Icons.tune_rounded, size: 15),
                                      label: const Text('Kiểm kê', style: TextStyle(fontSize: 12)),
                                    ),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 38),
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                      ),
                                      onPressed: () {
                                        ctrl.setPosOrderType('PURCHASE');
                                        ctrl.addProductToCart(p);
                                        widget.onSwitchToPos();
                                      },
                                      icon: const Icon(Icons.add, size: 15),
                                      label: const Text('Nhập kho', style: TextStyle(fontSize: 12)),
                                    ),
                                  ],
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                    ),
                                    onPressed: () {
                                      ctrl.setPosOrderType('SALE');
                                      ctrl.addProductToCart(p);
                                      widget.onSwitchToPos();
                                    },
                                    icon: const Icon(Icons.shopping_cart_checkout, size: 15),
                                    label: const Text('Bán ngay', style: TextStyle(fontSize: 12)),
                                  ),
                                ],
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
        );

        final semantic = context.appColors;
        final colors = Theme.of(context).colorScheme;
        final lowCount = ctrl.criticalLowStockProducts.length;

        return ListView(
          padding: pagePad,
          children: [
            // Tổng quan tồn kho trực quan
            ResponsiveKpiGrid(
              maxColumns: ctrl.isOwner ? 4 : 3,
              minItemWidth: 155,
              spacing: gap,
              children: [
                ModernKpiCard(
                  label: 'Tổng mặt hàng',
                  value: '${ctrl.products.length} SP',
                  subtitle: 'Đang theo dõi kho',
                  icon: Icons.inventory_2_rounded,
                  accentColor: colors.primary,
                  accentBg: colors.primaryContainer.withValues(alpha: 0.7),
                  onTap: () => setState(() => _stockFilter = 'ALL'),
                ),
                if (ctrl.isOwner)
                  ModernKpiCard(
                    label: 'Giá trị tồn kho',
                    value: AppFormatters.formatCompact(ctrl.totalInventoryCostValue),
                    subtitle: 'Tính theo giá vốn',
                    icon: Icons.account_balance_wallet_rounded,
                    accentColor: semantic.info,
                    accentBg: semantic.infoBg,
                  ),
                ModernKpiCard(
                  label: 'Sắp hết hàng',
                  value: '$lowCount SP',
                  subtitle: lowCount > 0 ? 'Cần nhập thêm' : 'Tồn kho ổn định',
                  icon: Icons.warning_amber_rounded,
                  accentColor: lowCount > 0 ? semantic.warning : semantic.success,
                  accentBg: lowCount > 0 ? semantic.warningBg : semantic.successBg,
                  onTap: () => setState(() => _stockFilter = 'LOW'),
                ),
                ModernKpiCard(
                  label: 'Hết hàng (= 0)',
                  value: '${ctrl.outOfStockCount} SP',
                  subtitle: ctrl.outOfStockCount > 0 ? 'Cần bổ sung ngay' : 'Không có hàng hết',
                  icon: Icons.error_outline_rounded,
                  accentColor: ctrl.outOfStockCount > 0 ? semantic.danger : semantic.success,
                  accentBg: ctrl.outOfStockCount > 0 ? semantic.dangerBg : semantic.successBg,
                  onTap: () => setState(() => _stockFilter = 'OUT'),
                ),
              ],
            ),
            SizedBox(height: gap),

            // Top Action Bar
            Card(
              child: Padding(
                padding: cardPad,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: 'category',
                          icon: Icon(Icons.account_tree_outlined, size: 16),
                          label: Text('Theo Danh mục', style: TextStyle(fontSize: 12)),
                        ),
                        ButtonSegment(
                          value: 'supplier',
                          icon: Icon(Icons.local_shipping_outlined, size: 16),
                          label: Text('Theo NCC', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      selected: {ctrl.treeMode},
                      onSelectionChanged: (val) => ctrl.setTreeMode(val.first),
                    ),
                    if (ctrl.isOwner)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () => showCategoryDialog(context, ctrl),
                            icon: const Icon(Icons.create_new_folder_outlined, size: 17),
                            label: const Text('+ Danh mục'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () => showSupplierDialog(context, ctrl),
                            icon: const Icon(Icons.local_shipping_outlined, size: 17),
                            label: const Text('+ Nhà cung cấp'),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            onPressed: () => showProductDialog(context, ctrl),
                            icon: const Icon(Icons.add_box_outlined, size: 17),
                            label: const Text('+ Mặt hàng'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(height: gap),

            // Empty State Onboarding Banner
            if (ctrl.categories.isEmpty && ctrl.suppliers.isEmpty && ctrl.products.isEmpty) ...[
              Container(
                padding: cardPad,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF134E4A), Color(0xFF0F172A)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Khởi tạo dữ liệu tự do 100%',
                      style: TextStyle(color: Colors.tealAccent, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Chào mừng bạn! Hãy tự tạo Danh mục, Nhà cung cấp và Mặt hàng theo đúng mô hình kinh doanh của bạn.',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => showCategoryDialog(context, ctrl),
                          child: const Text('Bước 1: + Tự tạo Danh mục'),
                        ),
                        FilledButton.tonal(
                          onPressed: () => showSupplierDialog(context, ctrl),
                          child: const Text('Bước 2: + Tự tạo Nhà cung cấp'),
                        ),
                        FilledButton.tonal(
                          onPressed: () => showProductDialog(context, ctrl),
                          child: const Text('Bước 3: + Tự thêm Mặt hàng'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: gap),
            ],

            ResponsiveTwoPane(
              left: treeAndSuppliersPane,
              right: productsPane,
              leftFlex: 4,
              rightFlex: 7,
              gap: gap,
            ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryTreeNode(BuildContext context, CategoryNode cat) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final nodeKey = 'cat-${cat.id}';
    final isExp = ctrl.expandedNodeKeys.contains(nodeKey);
    final children = ctrl.categories.where((c) => c.parentId == cat.id).toList();
    final subtreeIds = ctrl.getCategorySubtreeIds(cat.id);
    final prodCount = ctrl.products.where((p) => subtreeIds.contains(p.categoryId)).length;
    final directSups = ctrl.suppliers.where((s) => s.categoryIds.contains(cat.id)).toList();
    final isSelected = ctrl.selectedCategoryId == cat.id && ctrl.selectedSupplierId == null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: isSelected
            ? (isDark ? Colors.teal.shade900.withValues(alpha: 0.5) : Colors.teal.shade50)
            : (isDark ? const Color(0xFF152238) : Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isSelected
                ? Colors.teal
                : (isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 12, right: 4),
            minLeadingWidth: 24,
            horizontalTitleGap: 10,
            onTap: () => ctrl.selectTreeFilter(categoryId: cat.id, supplierId: null),
            leading: Text(cat.icon, style: const TextStyle(fontSize: 18)),
            title: Text(
              '${cat.name} ($prodCount SP)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (directSups.isNotEmpty || children.isNotEmpty)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                    icon: Icon(isExp ? Icons.expand_less : Icons.expand_more, size: 18),
                    onPressed: () => ctrl.toggleNodeExpand(nodeKey),
                  ),
                PopupMenuButton<String>(
                  tooltip: 'Thao tác danh mục',
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_vert, size: 18),
                  onSelected: (action) {
                    if (action == 'add_child') {
                      showCategoryDialog(context, ctrl, defaultParentId: cat.id);
                    } else if (action == 'edit') {
                      showCategoryDialog(context, ctrl, editCategory: cat);
                    } else if (action == 'delete') {
                      _confirmDeleteCategory(cat);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'add_child',
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_outline, size: 18, color: Colors.teal),
                          SizedBox(width: 8),
                          Text('Thêm danh mục con'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Sửa danh mục'),
                        ],
                      ),
                    ),
                    if (ctrl.isOwner)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Xóa danh mục', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (isExp && (directSups.isNotEmpty || children.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 8, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...directSups.map((sup) => InkWell(
                        onTap: () => ctrl.selectTreeFilter(categoryId: cat.id, supplierId: sup.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                          child: Text(
                            '🚚 ${sup.name}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: ctrl.selectedSupplierId == sup.id ? FontWeight.bold : FontWeight.normal,
                              color: isDark ? Colors.indigoAccent : Colors.indigo.shade700,
                            ),
                          ),
                        ),
                      )),
                  ...children.map((child) => _buildCategoryTreeNode(context, child)),
                ],
              ),
            ),
        ],
      ),
      ),
    );
  }

  Widget _buildSupplierCard(
    BuildContext context,
    SupplierModel sup, {
    bool selectable = false,
    bool showCategories = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected =
        selectable && ctrl.selectedSupplierId == sup.id && ctrl.selectedCategoryId == null;
    final supCats = showCategories
        ? ctrl.categories.where((c) => sup.categoryIds.contains(c.id)).toList()
        : const <CategoryNode>[];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isSelected
            ? (isDark ? Colors.indigo.shade900.withValues(alpha: 0.5) : Colors.indigo.shade50)
            : (isDark ? const Color(0xFF152238) : Colors.grey.shade50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isSelected
                ? Colors.indigo
                : (isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: selectable
              ? () => ctrl.selectTreeFilter(categoryId: null, supplierId: sup.id)
              : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.indigo.shade900.withValues(alpha: 0.6)
                            : Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Text('🚚', style: TextStyle(fontSize: 18)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sup.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'SĐT: ${sup.phone.isEmpty ? "---" : sup.phone}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Nợ phải trả: ${AppFormatters.formatVnd(sup.payableDebt)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: sup.payableDebt > 0
                                  ? (isDark ? Colors.orangeAccent : Colors.deepOrange.shade700)
                                  : (isDark ? Colors.tealAccent : Colors.teal.shade700),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (supCats.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              supCats.map((c) => '${c.icon} ${c.name}').join(' • '),
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (ctrl.isOwner)
                      PopupMenuButton<String>(
                        tooltip: 'Thao tác nhà cung cấp',
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.more_vert, size: 18),
                        onSelected: (action) {
                          if (action == 'ledger') {
                            showSupplierLedgerDialog(context, ctrl, sup);
                          } else if (action == 'pay') {
                            showPaySupplierDebtDialog(context, ctrl, sup);
                          } else if (action == 'edit') {
                            showSupplierDialog(context, ctrl, editSupplier: sup);
                          } else if (action == 'delete') {
                            _confirmDeleteSupplier(sup);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'ledger',
                            child: Row(
                              children: [
                                Icon(Icons.receipt_long_outlined, size: 18, color: Colors.indigo),
                                SizedBox(width: 8),
                                Text('Sổ công nợ NCC'),
                              ],
                            ),
                          ),
                          if (sup.payableDebt > 0)
                            const PopupMenuItem(
                              value: 'pay',
                              child: Row(
                                children: [
                                  Icon(Icons.payments_outlined, size: 18, color: Colors.teal),
                                  SizedBox(width: 8),
                                  Text('Trả nợ NCC'),
                                ],
                              ),
                            ),
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Sửa nhà cung cấp'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Xóa nhà cung cấp', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (ctrl.isOwner) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => showSupplierLedgerDialog(context, ctrl, sup),
                        icon: const Icon(Icons.receipt_long_outlined, size: 15),
                        label: const Text('Sổ nợ', style: TextStyle(fontSize: 12)),
                      ),
                      if (sup.payableDebt > 0)
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () => showPaySupplierDebtDialog(context, ctrl, sup),
                          icon: const Icon(Icons.payments_outlined, size: 15),
                          label: const Text('Trả nợ', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSupplierTreeNode(BuildContext context, SupplierModel sup) {
    return _buildSupplierCard(context, sup, selectable: true, showCategories: true);
  }
}
