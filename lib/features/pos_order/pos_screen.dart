import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/controllers/business_controller.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/vietqr_helper.dart';
import '../../core/widgets/barcode_scanner_dialog.dart';
import '../../core/widgets/modern_ui.dart';
import '../../core/widgets/quick_amount_chips.dart';
import '../reports_cashflow/dialogs/order_receipt_dialog.dart';
import 'dialogs/quick_debt_customer_dialog.dart';

class PosOrderScreen extends StatefulWidget {
  final BusinessController controller;

  final VoidCallback? onOpenCatalog;

  const PosOrderScreen({
    super.key,
    required this.controller,
    this.onOpenCatalog,
  });

  @override
  State<PosOrderScreen> createState() => _PosOrderScreenState();
}

class _PosOrderScreenState extends State<PosOrderScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController(text: '0');
  final TextEditingController _paidCtrl = TextEditingController(text: '0');
  final TextEditingController _noteCtrl = TextEditingController();

  final _checkoutKey = GlobalKey();
  static const _productPageSize = 12;
  int _productLimit = _productPageSize;
  String _searchQuery = '';

  void _setSearch(String query) {
    setState(() {
      _searchQuery = query.trim();
      _productLimit = _productPageSize;
    });
  }

  void _selectCategory(int? id) {
    setState(() => _productLimit = _productPageSize);
    ctrl.setPosCategoryFilter(id);
  }

  int _selectedHouseholdId = 0; // 0 = Khách lẻ
  String? _selectedBuyerMember;
  int? _selectedSupplierId;
  int _containerOwedDelta = 0;
  String _paymentMethod = 'CASH';
  bool _isSubmitting = false;
  int _lastSyncedSubtotal = -1;

  BusinessController get ctrl => widget.controller;

  int get _discount =>
      AppFormatters.parseVnd(_discountCtrl.text).clamp(0, ctrl.posSubtotal);
  int get _finalTotal => max(0, ctrl.posSubtotal - _discount);
  int get _paidAmount => max(0, AppFormatters.parseVnd(_paidCtrl.text));
  int get _debtAmount => max(0, _finalTotal - _paidAmount);
  int get _changeDue => max(0, _paidAmount - _finalTotal);

  @override
  void initState() {
    super.initState();
    ctrl.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    ctrl.removeListener(_onControllerChanged);
    _searchCtrl.dispose();
    _discountCtrl.dispose();
    _paidCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    // Tự động đồng bộ tiền khách trả khi giỏ hàng thay đổi (vd: bấm "Bán ngay" từ màn Danh mục)
    if (ctrl.posSubtotal != _lastSyncedSubtotal) {
      _lastSyncedSubtotal = ctrl.posSubtotal;
      if (_selectedHouseholdId == 0 || ctrl.posCart.isEmpty) {
        _syncPaidAmountToTotal();
      }
      if (ctrl.posCart.isEmpty && _containerOwedDelta != 0) {
        _containerOwedDelta = 0;
      }
    }
    if (!ctrl.posCart.any((i) => i.product.trackReturnableShell) &&
        _containerOwedDelta != 0) {
      _containerOwedDelta = 0;
    }
  }

  void _syncPaidAmountToTotal() {
    _paidCtrl.text = CurrencyInputFormatter.format(_finalTotal);
  }

  Future<void> _showEditCartItemDialog(int index, CartItemModel item) async {
    final qtyCtrl = TextEditingController(
      text: item.qty % 1 == 0
          ? item.qty.toInt().toString()
          : item.qty.toString(),
    );
    final priceCtrl = TextEditingController(
      text: CurrencyInputFormatter.format(item.customUnitPrice),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Chỉnh sửa: ${item.product.name}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Số lượng (${item.unitLabel})',
                hintText: 'VD: 0.5, 2, 10...',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                CurrencyInputFormatter(),
              ],
              decoration: InputDecoration(
                labelText: 'Đơn giá / ${item.unitLabel}',
                suffixText: 'VNĐ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final parsedQty =
          double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? item.qty;
      final parsedPrice = AppFormatters.parseVnd(priceCtrl.text);
      ctrl.updateCartItem(index, qty: parsedQty, customUnitPrice: parsedPrice);
      if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
    }

    qtyCtrl.dispose();
    priceCtrl.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting || ctrl.posCart.isEmpty) return;
    final isSale = ctrl.posOrderType == 'SALE';

    int resolvedHouseholdId = _selectedHouseholdId;
    String? resolvedBuyerMember = _selectedBuyerMember;

    // Nếu chọn Khách lẻ nhưng khách trả thiếu (có ghi nợ) -> bật hộp thoại nhập tên tạo nhanh phiếu nợ ngay tại POS!
    if (isSale && resolvedHouseholdId == 0 && _debtAmount > 0) {
      final hh = await showQuickDebtCustomerDialog(
        context,
        ctrl,
        totalAmount: _finalTotal,
        paidAmount: min(_paidAmount, _finalTotal),
        debtAmount: _debtAmount,
        containerOwedDelta: _containerOwedDelta,
      );
      if (hh == null || !mounted) return;
      resolvedHouseholdId = hh.id;
      resolvedBuyerMember = hh.headName;
      setState(() {
        _selectedHouseholdId = hh.id;
        _selectedBuyerMember = hh.members.firstOrNull ?? hh.headName;
      });
    }

    if (!isSale && _debtAmount > 0 && ctrl.suppliers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa có Nhà cung cấp để ghi nợ nhập hàng. Vui lòng tạo NCC trước hoặc trả đủ 100%.',
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Cảnh báo nếu bán vượt tồn kho hiện tại
    if (isSale) {
      final overStockItems = ctrl.posCart
          .where((item) => item.baseDeductionQty > item.product.stockQty)
          .toList();
      if (overStockItems.isNotEmpty) {
        final names = overStockItems
            .map(
              (i) =>
                  '• ${i.product.name} (cần ${i.baseDeductionQty}, tồn ${i.product.stockQty} ${i.product.baseUnit})',
            )
            .join('\n');
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('⚠️ Cảnh báo vượt tồn kho'),
            content: Text(
              'Các mặt hàng sau vượt quá số lượng tồn hiện tại:\n\n$names\n\nBạn vẫn muốn tiếp tục xuất đơn?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Kiểm tra lại'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.orange.shade800,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Vẫn bán'),
              ),
            ],
          ),
        );
        if (proceed != true) return;
      }
    }

    final validSupId = !isSale && ctrl.suppliers.isNotEmpty
        ? (ctrl.suppliers.any((s) => s.id == _selectedSupplierId)
              ? _selectedSupplierId
              : ctrl.suppliers.first.id)
        : null;

    setState(() => _isSubmitting = true);
    final err = await ctrl.submitPosOrder(
      discount: _discount,
      paidAmount: min(_paidAmount, _finalTotal),
      paymentMethod: _paymentMethod,
      dateStr: AppFormatters.todayIsoDate(),
      householdId: isSale && resolvedHouseholdId > 0
          ? resolvedHouseholdId
          : null,
      buyerMemberName: resolvedBuyerMember,
      supplierId: validSupId,
      containerOwedDelta: isSale ? _containerOwedDelta : 0,
      note: _noteCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _discountCtrl.text = '0';
      _paidCtrl.text = '0';
      _noteCtrl.clear();
      _containerOwedDelta = 0;
      _selectedHouseholdId = 0;
      _selectedBuyerMember = null;
      _paymentMethod = 'CASH';
    });
    final offlineNotice = ctrl.lastOfflineQueuedNotice;
    final completedOrder = ctrl.lastCompletedOrder;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          offlineNotice ??
              (isSale
                  ? 'Chốt đơn bán thành công! Tồn kho, sổ quỹ & sổ nợ đã được đồng bộ.'
                  : 'Nhập kho thành công! Tồn kho & công nợ NCC đã được đồng bộ.'),
        ),
        backgroundColor: offlineNotice != null
            ? Colors.amber.shade800
            : Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (isSale && offlineNotice == null && completedOrder != null && mounted) {
      await showOrderReceiptDialog(context, ctrl, completedOrder);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSale = !ctrl.isOwner || ctrl.posOrderType == 'SALE';
    final selectedHh = ctrl.households
        .where((h) => h.id == _selectedHouseholdId)
        .firstOrNull;
    final hasShellItems =
        isSale && ctrl.posCart.any((i) => i.product.trackReturnableShell);

    final willExceedCreditLimit =
        selectedHh != null &&
        (selectedHh.currentDebt + _debtAmount) > selectedHh.creditLimit;

    // Lọc sản phẩm cho khu vực chọn nhanh
    final pickerSubtree = ctrl.posCategoryFilter != null
        ? ctrl.getCategorySubtreeIds(ctrl.posCategoryFilter)
        : null;
    final pickerProducts = ctrl.products.where((p) {
      if (pickerSubtree != null && !pickerSubtree.contains(p.categoryId)) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        if (!AppFormatters.matchesSearch('${p.name} ${p.sku}', _searchQuery)) {
          return false;
        }
      }
      return true;
    }).toList();

    final validSupplierId = ctrl.suppliers.isNotEmpty
        ? (ctrl.suppliers.any((s) => s.id == _selectedSupplierId)
              ? _selectedSupplierId
              : ctrl.suppliers.first.id)
        : null;

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final picker = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (ctrl.isOwner) ...[
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: 'SALE',
                    icon: Icon(Icons.point_of_sale, size: 18),
                    label: Text(
                      'Bán hàng',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  ButtonSegment(
                    value: 'PURCHASE',
                    icon: Icon(Icons.move_to_inbox, size: 18),
                    label: Text(
                      'Nhập kho',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
                selected: {ctrl.posOrderType},
                onSelectionChanged: (v) {
                  ctrl.setPosOrderType(v.first);
                  if (_selectedHouseholdId == 0 || v.first == 'PURCHASE') {
                    _syncPaidAmountToTotal();
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            Text(
              'Chọn mặt hàng',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),

            if (ctrl.products.isEmpty) ...[
              ModernEmptyState(
                icon: Icons.inventory_2_outlined,
                title: ctrl.isRefreshing
                    ? 'Đang tải mặt hàng…'
                    : 'Cửa hàng chưa có mặt hàng',
                message: ctrl.isRefreshing
                    ? 'Đang đồng bộ danh sách sản phẩm từ máy chủ.'
                    : 'Thêm mặt hàng trong Danh mục để bắt đầu bán hàng nhanh.',
                action: (!ctrl.isRefreshing && widget.onOpenCatalog != null)
                    ? FilledButton.tonalIcon(
                        onPressed: widget.onOpenCatalog,
                        icon: const Icon(Icons.grid_view_rounded, size: 18),
                        label: const Text('Mở danh mục'),
                      )
                    : null,
              ),
            ] else ...[
              // Thanh tìm kiếm nhanh + nút Quét mã vạch Camera trên POS
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: AppLayout.inputHeight,
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Tên hàng hoặc SKU',
                          prefixIcon: const Icon(Icons.search_rounded, size: 19),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    _setSearch('');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 0,
                          ),
                        ),
                        onChanged: _setSearch,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: AppLayout.inputHeight,
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () async {
                        final code = await showBarcodeScannerDialog(
                          context,
                          title: 'Quét mã vạch thêm vào giỏ',
                        );
                        if (code == null || !context.mounted) return;
                        final cleanCode = code.trim().toLowerCase();
                        final matched = ctrl.products
                            .where(
                              (p) => p.sku.trim().toLowerCase() == cleanCode,
                            )
                            .firstOrNull;
                        if (matched != null) {
                          ctrl.addProductToCart(matched);
                          if (_selectedHouseholdId == 0) {
                            _syncPaidAmountToTotal();
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '✅ Đã thêm "${matched.name}" vào giỏ hàng!',
                              ),
                              backgroundColor: const Color(0xFF0F766E),
                              duration: const Duration(seconds: 2),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } else {
                          _searchCtrl.text = code;
                          _setSearch(code);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Không tìm thấy mã "$code" trong kho. Hãy kiểm tra lại SKU sản phẩm.',
                              ),
                              backgroundColor: Colors.orange.shade800,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.qr_code_scanner, size: 18),
                      label: const Text(
                        'Quét mã',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
              if (ctrl.categories.isNotEmpty) ...[
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text(
                          'Tất cả',
                          style: TextStyle(fontSize: 11),
                        ),
                        selected: ctrl.posCategoryFilter == null,
                        onSelected: (_) => _selectCategory(null),
                      ),
                      const SizedBox(width: 6),
                      ...ctrl.categories
                          .where((c) => c.parentId == null)
                          .map(
                            (c) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  '${c.icon} ${c.name}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                selected: ctrl.posCategoryFilter == c.id,
                                onSelected: (_) => _selectCategory(
                                  ctrl.posCategoryFilter == c.id ? null : c.id,
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (pickerProducts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Không tìm thấy mặt hàng phù hợp.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, box) {
                    final visible = pickerProducts.take(_productLimit).toList();
                    final useTwoCols = box.maxWidth >= 560;
                    if (!useTwoCols) {
                      return Column(
                        children: [
                          for (final product in visible)
                            _ProductPickerTile(
                              product: product,
                              isSale: isSale,
                              inCartQty: ctrl.posCart
                                  .where((i) => i.product.id == product.id)
                                  .fold<double>(0, (s, i) => s + i.qty),
                              onAdd: () => ctrl.addProductToCart(product),
                            ),
                        ],
                      );
                    }
                    final rows = <Widget>[];
                    for (var i = 0; i < visible.length; i += 2) {
                      final left = visible[i];
                      final right = i + 1 < visible.length ? visible[i + 1] : null;
                      rows.add(
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _ProductPickerTile(
                                  product: left,
                                  isSale: isSale,
                                  inCartQty: ctrl.posCart
                                      .where((c) => c.product.id == left.id)
                                      .fold<double>(0, (s, c) => s + c.qty),
                                  onAdd: () => ctrl.addProductToCart(left),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: right != null
                                    ? _ProductPickerTile(
                                        product: right,
                                        isSale: isSale,
                                        inCartQty: ctrl.posCart
                                            .where((c) => c.product.id == right.id)
                                            .fold<double>(0, (s, c) => s + c.qty),
                                        onAdd: () => ctrl.addProductToCart(right),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return Column(children: rows);
                  },
                ),
              if (pickerProducts.length > _productLimit)
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _productLimit += _productPageSize),
                  icon: const Icon(Icons.expand_more),
                  label: Text(
                    'Xem thêm (${pickerProducts.length - _productLimit})',
                  ),
                ),
            ],
          ],
        ),
      ),
    );

    final cart = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Giỏ hàng (${ctrl.posCart.length})',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (ctrl.posCart.isNotEmpty)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    onPressed: () {
                      ctrl.clearCart();
                      setState(() {
                        _paidCtrl.text = '0';
                        _discountCtrl.text = '0';
                        _containerOwedDelta = 0;
                      });
                    },
                    icon: const Icon(Icons.delete_sweep, size: 16),
                    label: const Text('Xóa giỏ'),
                  ),
              ],
            ),
            const Divider(),
            if (ctrl.posCart.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: ModernEmptyState(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Giỏ hàng đang trống',
                  message: 'Chạm vào mặt hàng bên trên hoặc quét mã vạch để lên đơn nhanh.',
                ),
              )
            else
              ...List.generate(ctrl.posCart.length, (idx) {
                final item = ctrl.posCart[idx];
                final p = item.product;
                final exceedsStock =
                    isSale && item.baseDeductionQty > p.stockQty;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: exceedsStock
                        ? (isDark
                              ? Colors.orange.shade900.withValues(alpha: 0.25)
                              : Colors.orange.shade50)
                        : (isDark
                              ? const Color(0xFF152238)
                              : Colors.grey.shade50),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: exceedsStock
                          ? Colors.orange
                          : (isDark
                                ? const Color(0xFF1E293B)
                                : Colors.grey.shade300),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _showEditCartItemDialog(idx, item),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    AppFormatters.formatVnd(item.lineTotal),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? Colors.tealAccent
                                          : Colors.teal.shade800,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.edit_outlined,
                                    size: 14,
                                    color: Colors.grey,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close,
                              size: 16,
                              color: Colors.red,
                            ),
                            onPressed: () {
                              ctrl.updateCartItem(idx, qty: 0);
                              if (_selectedHouseholdId == 0) {
                                _syncPaidAmountToTotal();
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (p.hasPackUnit) ...[
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                p.baseUnit,
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: !item.usePackUnit,
                              onSelected: (_) {
                                ctrl.updateCartItem(idx, usePackUnit: false);
                                if (_selectedHouseholdId == 0) {
                                  _syncPaidAmountToTotal();
                                }
                              },
                            ),
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                p.packRate >= 1
                                    ? '${p.packUnitName} (${p.packRate % 1 == 0 ? p.packRate.toInt() : p.packRate} ${p.baseUnit})'
                                    : '${p.packUnitName} (1 ${p.baseUnit} = ${double.parse((1.0 / p.packRate).toStringAsFixed(2))})',
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: item.usePackUnit,
                              onSelected: (_) {
                                ctrl.updateCartItem(idx, usePackUnit: true);
                                if (_selectedHouseholdId == 0) {
                                  _syncPaidAmountToTotal();
                                }
                              },
                            ),
                          ] else
                            Text(
                              'ĐVT: ${p.baseUnit}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Giảm số lượng',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.remove_circle_outline,
                                  size: 20,
                                ),
                                onPressed: () {
                                  ctrl.updateCartItem(idx, qty: item.qty - 1);
                                  if (_selectedHouseholdId == 0) {
                                    _syncPaidAmountToTotal();
                                  }
                                },
                              ),
                              InkWell(
                                onTap: () => _showEditCartItemDialog(idx, item),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    '${item.qty % 1 == 0 ? item.qty.toInt() : item.qty}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Tăng số lượng',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  size: 20,
                                  color: Colors.teal,
                                ),
                                onPressed: () {
                                  ctrl.updateCartItem(idx, qty: item.qty + 1);
                                  if (_selectedHouseholdId == 0) {
                                    _syncPaidAmountToTotal();
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      Text(
                        'Đơn giá: ${AppFormatters.formatVnd(item.customUnitPrice)}/${item.unitLabel} • ${isSale ? "Trừ kho" : "Cộng kho"}: ${item.baseDeductionQty} ${p.baseUnit}'
                        '${exceedsStock ? " ⚠️ (Tồn: ${p.stockQty})" : ""}',
                        style: TextStyle(
                          fontSize: 11,
                          color: exceedsStock
                              ? Colors.orange.shade800
                              : Colors.grey,
                          fontWeight: exceedsStock
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );

    final checkout = Card(
      key: _checkoutKey,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isSale ? 'Thanh toán đơn bán' : 'Thanh toán đơn nhập',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const Divider(),

            if (isSale) ...[
              DropdownButtonFormField<int>(
                initialValue:
                    ctrl.households.any((h) => h.id == _selectedHouseholdId)
                    ? _selectedHouseholdId
                    : 0,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Khách hàng / Hộ Gia Đình',
                  prefixIcon: Icon(Icons.family_restroom_outlined),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem(value: 0, child: Text('Khách lẻ')),
                  ...ctrl.households.map(
                    (h) => DropdownMenuItem(
                      value: h.id,
                      child: Text(
                        '${h.name} (Nợ: ${AppFormatters.formatVnd(h.currentDebt)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) {
                  setState(() {
                    _selectedHouseholdId = v ?? 0;
                    final hh = ctrl.households
                        .where((h) => h.id == _selectedHouseholdId)
                        .firstOrNull;
                    _selectedBuyerMember = hh?.members.firstOrNull;
                    if (_selectedHouseholdId == 0) {
                      _syncPaidAmountToTotal();
                    }
                  });
                },
              ),
              if (selectedHh != null && selectedHh.members.length > 1) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue:
                      selectedHh.members.contains(_selectedBuyerMember)
                      ? _selectedBuyerMember
                      : selectedHh.members.firstOrNull,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Người đại diện trong hộ đi mua',
                    prefixIcon: Icon(Icons.person_outline),
                    isDense: true,
                  ),
                  items: selectedHh.members
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text(m, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedBuyerMember = v),
                ),
              ],
            ] else ...[
              if (ctrl.suppliers.isEmpty)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.orange.shade300),
                  ),
                  child: Text(
                    'Chưa có Nhà cung cấp. Nếu muốn ghi nợ nhập hàng, hãy tạo NCC ở tab Danh mục trước.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange.shade900,
                    ),
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: validSupplierId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Chọn Nhà cung cấp nhập hàng',
                    prefixIcon: Icon(Icons.local_shipping_outlined),
                    isDense: true,
                  ),
                  items: ctrl.suppliers
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.id,
                          child: Text(s.name, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedSupplierId = v),
                ),
            ],

            if (hasShellItems) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.indigo.shade900.withValues(alpha: 0.3)
                      : Colors.indigo.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.indigo.shade200),
                ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '🍾 Vỏ bình / két đi kèm:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            _containerOwedDelta == 0
                                ? 'Không đổi'
                                : _containerOwedDelta > 0
                                    ? 'Giao thêm $_containerOwedDelta vỏ'
                                    : 'Khách trả ${_containerOwedDelta.abs()} vỏ',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: _containerOwedDelta > 0
                                  ? Colors.deepOrange
                                  : _containerOwedDelta < 0
                                      ? Colors.teal
                                      : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () =>
                                  setState(() => _containerOwedDelta--),
                              icon: const Icon(Icons.remove, size: 16),
                              label: const Text('Khách trả vỏ',
                                  style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () =>
                                  setState(() => _containerOwedDelta++),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Giao vỏ',
                                  style: TextStyle(fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
              ),
            ],
            const SizedBox(height: 14),

            // Chiết khấu & Tổng tiền
            Row(
              children: [
                const Expanded(
                  child: Text('Tạm tính:', style: TextStyle(fontSize: 13)),
                ),
                Text(
                  AppFormatters.formatVnd(ctrl.posSubtotal),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _discountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                CurrencyInputFormatter(),
              ],
              decoration: InputDecoration(
                labelText: 'Chiết khấu / Giảm giá',
                prefixIcon: const Icon(Icons.discount_outlined, size: 18),
                suffixText: 'VNĐ',
                suffixStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : Colors.grey.shade700,
                  fontSize: 12,
                ),
                isDense: true,
              ),
              onChanged: (_) => setState(() {
                if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
              }),
            ),
            const SizedBox(height: 12),

            // Tổng thanh toán nổi bật
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.teal.shade900.withValues(alpha: 0.4)
                    : const Color(0xFFCCFBF1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Tổng thanh toán',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppFormatters.formatVnd(_finalTotal),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      color: isDark
                          ? Colors.tealAccent
                          : const Color(0xFF0F766E),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tiền khách đưa
            TextField(
              controller: _paidCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                CurrencyInputFormatter(),
              ],
              decoration: InputDecoration(
                labelText: isSale
                    ? 'Tiền khách trả ngay'
                    : 'Tiền trả ngay cho NCC',
                prefixIcon: const Icon(Icons.payments_outlined, size: 18),
                suffixText: 'VNĐ',
                suffixStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.tealAccent : Colors.teal.shade800,
                  fontSize: 12,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),

            // Chọn nhanh tiền thanh toán
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text(
                    'Trả đủ 100%',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  backgroundColor: isDark
                      ? Colors.teal.shade800
                      : Colors.teal.shade100,
                  onPressed: () => setState(() => _syncPaidAmountToTotal()),
                ),
                ActionChip(
                  label: const Text(
                    'Ghi nợ 100% (0đ)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  backgroundColor: isDark
                      ? Colors.red.shade900
                      : Colors.red.shade50,
                  onPressed: () => setState(() => _paidCtrl.text = '0'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            QuickAmountChips(
              amounts: const [50000, 100000, 200000, 500000],
              onSelectAmount: (amt) => setState(
                () => _paidCtrl.text = CurrencyInputFormatter.format(amt),
              ),
            ),
            const SizedBox(height: 10),

            // Tiền thừa trả khách
            if (_changeDue > 0)
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.green.shade900.withValues(alpha: 0.35)
                      : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade400),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Tiền thừa trả khách',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? Colors.greenAccent
                              : Colors.green.shade800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppFormatters.formatVnd(_changeDue),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: isDark
                            ? Colors.greenAccent
                            : Colors.green.shade800,
                      ),
                    ),
                  ],
                ),
              ),

            // Hiển thị Số tiền ghi nợ
            if (_debtAmount > 0) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.red.shade900.withValues(alpha: 0.3)
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isSale ? 'Tiền ghi nợ' : 'Nợ nhà cung cấp',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? Colors.redAccent
                                  : Colors.red.shade800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppFormatters.formatVnd(_debtAmount),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: isDark
                                ? Colors.redAccent
                                : Colors.red.shade700,
                          ),
                        ),
                      ],
                    ),
                    if (isSale && _selectedHouseholdId == 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Bạn sẽ nhập tên khách khi lưu đơn có ghi nợ.',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? Colors.orangeAccent
                                : Colors.deepOrange.shade800,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (willExceedCreditLimit)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.orange,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'CẢNH BÁO: Tổng nợ mới (${AppFormatters.formatVnd(selectedHh.currentDebt + _debtAmount)}) sẽ vượt hạn mức nợ (${AppFormatters.formatVnd(selectedHh.creditLimit)})!',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
            ],

            // Phương thức thanh toán
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                const ButtonSegment(
                  value: 'CASH',
                  icon: Icon(Icons.payments_outlined, size: 16),
                  label: Text('Tiền mặt', style: TextStyle(fontSize: 12)),
                ),
                const ButtonSegment(
                  value: 'BANK',
                  icon: Icon(Icons.qr_code, size: 16),
                  label: Text('Chuyển khoản', style: TextStyle(fontSize: 12)),
                ),
                if (isSale)
                  const ButtonSegment(
                    value: 'DEBT',
                    icon: Icon(Icons.receipt_long_outlined, size: 16),
                    label: Text('Ghi nợ', style: TextStyle(fontSize: 12)),
                  ),
              ],
              selected: {
                if (isSale && _paidAmount == 0 && _finalTotal > 0 && _paymentMethod == 'CASH')
                  'DEBT'
                else
                  _paymentMethod,
              },
              onSelectionChanged: (v) {
                final sel = v.first;
                setState(() {
                  if (sel == 'DEBT') {
                    _paymentMethod = 'CASH';
                    _paidCtrl.text = '0';
                  } else {
                    _paymentMethod = sel;
                    if (_paidAmount == 0 && _finalTotal > 0) {
                      _syncPaidAmountToTotal();
                    }
                  }
                });
              },
            ),
            if (isSale && _paymentMethod == 'BANK' && ctrl.posCart.isNotEmpty) ...[
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final store = ctrl.storeConfig;
                  final cleanAcc = VietQrHelper.cleanAccountNumber(store.bankAccount);
                  final qrAmount = _paidAmount > 0 ? _paidAmount : _finalTotal;
                  final addInfo = 'Thanh toan don hang ${store.storeName}';
                  final qr = VietQrHelper.forStore(
                    bankName: store.bankName,
                    bankAccount: store.bankAccount,
                    bankHolder: store.bankHolder,
                    amount: qrAmount,
                    addInfo: addInfo,
                  );
                  final payload = qr?.payload;
                  final semantic = context.appColors;

                  if (payload == null) {
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: semantic.warningBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: semantic.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Chưa cấu hình STK ngân hàng trong Cài đặt cửa hàng để hiện mã VietQR tại quầy.',
                        style: theme.textTheme.bodySmall,
                      ),
                    );
                  }

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: semantic.subtleSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: semantic.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Mã VietQR tại quầy',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Quét VietQR thanh toán'),
                                    content: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 360),
                                      child: VietQrCard(
                                        payload: payload,
                                        bankName: store.bankName,
                                        accountNumber: cleanAcc,
                                        accountHolder: store.bankHolder,
                                        amount: qrAmount,
                                        addInfo: addInfo,
                                        qrSize: 230,
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Đóng'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              icon: const Icon(Icons.fullscreen_rounded, size: 18),
                              label: const Text('Phóng to'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        VietQrCard(
                          payload: payload,
                          bankName: store.bankName,
                          accountNumber: cleanAcc,
                          accountHolder: store.bankHolder,
                          amount: qrAmount,
                          addInfo: addInfo,
                          qrSize: 150,
                          showDownloadButton: false,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 10),

            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Ghi chú đơn hàng',
                prefixIcon: Icon(Icons.note_outlined, size: 18),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: (ctrl.posCart.isEmpty || _isSubmitting)
                    ? null
                    : _handleSubmit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _isSubmitting
                      ? 'Đang lưu đơn…'
                      : (isSale ? 'Lưu đơn bán' : 'Xác nhận nhập kho'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = AppLayout.pagePadding(constraints.maxWidth);
        final gap = AppLayout.gap(constraints.maxWidth);
        if (constraints.maxWidth >= AppLayout.expandedMin) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: ListView(
                  primary: false,
                  padding: padding,
                  children: [picker],
                ),
              ),
              VerticalDivider(width: 1, color: colors.outlineVariant),
              Expanded(
                flex: 5,
                child: ListView(
                  primary: false,
                  padding: padding,
                  children: [cart, SizedBox(height: gap), checkout],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    picker,
                    SizedBox(height: gap),
                    cart,
                    SizedBox(height: gap),
                    checkout,
                  ],
                ),
              ),
            ),
            if (ctrl.posCart.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    top: BorderSide(color: context.appColors.cardBorder),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${ctrl.posCart.length} mặt hàng · Tổng cộng',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              AppFormatters.formatVnd(_finalTotal),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSale &&
                          _selectedHouseholdId == 0 &&
                          _debtAmount == 0 &&
                          _paymentMethod == 'CASH' &&
                          _discount == 0) ...[
                        IconButton.outlined(
                          tooltip: 'Tùy chỉnh thanh toán',
                          onPressed: () {
                            final target = _checkoutKey.currentContext;
                            if (target != null) {
                              Scrollable.ensureVisible(
                                target,
                                duration: const Duration(milliseconds: 250),
                              );
                            }
                          },
                          icon: const Icon(Icons.tune_rounded, size: 18),
                        ),
                        const SizedBox(width: 6),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: _isSubmitting ? null : _handleSubmit,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline, size: 17),
                          label: const Text('Thu tiền'),
                        ),
                      ] else
                        FilledButton.icon(
                          onPressed: () {
                            final target = _checkoutKey.currentContext;
                            if (target != null) {
                              Scrollable.ensureVisible(
                                target,
                                duration: const Duration(milliseconds: 250),
                              );
                            }
                          },
                          icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                          label: const Text('Thanh toán'),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ProductPickerTile extends StatelessWidget {
  final ProductModel product;
  final bool isSale;
  final double inCartQty;
  final VoidCallback onAdd;

  const _ProductPickerTile({
    required this.product,
    required this.isSale,
    this.inCartQty = 0,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final outOfStock = isSale && product.isOutOfStock;
    final lowStock = isSale && product.isLowStock;
    final price = AppFormatters.formatVnd(
      isSale ? product.retailPrice : product.costPrice,
    );
    final stockText = product.stockQty % 1 == 0
        ? product.stockQty.toInt().toString()
        : product.stockQty.toStringAsFixed(1);
    final inCartText = inCartQty % 1 == 0
        ? inCartQty.toInt().toString()
        : inCartQty.toStringAsFixed(1);

    final Color stockColor = outOfStock
        ? semantic.danger
        : lowStock
            ? semantic.warning
            : semantic.success;
    final Color stockBg = outOfStock
        ? semantic.dangerBg
        : lowStock
            ? semantic.warningBg
            : semantic.successBg;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: inCartQty > 0
            ? colors.primaryContainer.withValues(alpha: 0.22)
            : colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onAdd,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: inCartQty > 0
                    ? colors.primary.withValues(alpha: 0.45)
                    : semantic.cardBorder,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: inCartQty > 0
                        ? colors.primary
                        : colors.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: inCartQty > 0
                      ? Text(
                          inCartText,
                          style: TextStyle(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        )
                      : Icon(
                          Icons.inventory_2_rounded,
                          size: 19,
                          color: colors.onPrimaryContainer,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: stockBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              outOfStock ? 'Hết hàng' : 'Tồn $stockText ${product.baseUnit}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: stockColor,
                              ),
                            ),
                          ),
                          if (product.sku.isNotEmpty)
                            Text(
                              product.sku,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      price,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isSale ? colors.primary : colors.secondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '/${product.baseUnit}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: colors.onPrimaryContainer,
                    semanticLabel: 'Thêm vào giỏ',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
