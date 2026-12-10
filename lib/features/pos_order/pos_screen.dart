import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/models/models.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/barcode_scanner_dialog.dart';
import '../../core/widgets/quick_amount_chips.dart';
import 'dialogs/quick_debt_customer_dialog.dart';

class PosOrderScreen extends StatefulWidget {
  final BusinessController controller;

  const PosOrderScreen({super.key, required this.controller});

  @override
  State<PosOrderScreen> createState() => _PosOrderScreenState();
}

class _PosOrderScreenState extends State<PosOrderScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController(text: '0');
  final TextEditingController _paidCtrl = TextEditingController(text: '0');
  final TextEditingController _noteCtrl = TextEditingController();

  String _searchQuery = '';
  int _selectedHouseholdId = 0; // 0 = Khách lẻ
  String? _selectedBuyerMember;
  int? _selectedSupplierId;
  int _containerOwedDelta = 0;
  String _paymentMethod = 'CASH';
  bool _isSubmitting = false;
  int _lastSyncedSubtotal = -1;

  BusinessController get ctrl => widget.controller;

  int get _discount => AppFormatters.parseVnd(_discountCtrl.text).clamp(0, ctrl.posSubtotal);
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
    if (!ctrl.posCart.any((i) => i.product.trackReturnableShell) && _containerOwedDelta != 0) {
      _containerOwedDelta = 0;
    }
  }

  void _syncPaidAmountToTotal() {
    _paidCtrl.text = CurrencyInputFormatter.format(_finalTotal);
  }

  Future<void> _showEditCartItemDialog(int index, CartItemModel item) async {
    final qtyCtrl = TextEditingController(
      text: item.qty % 1 == 0 ? item.qty.toInt().toString() : item.qty.toString(),
    );
    final priceCtrl = TextEditingController(
      text: CurrencyInputFormatter.format(item.customUnitPrice),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Chỉnh sửa: ${item.product.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Số lượng (${item.unitLabel})',
                hintText: 'VD: 0.5, 2, 10...',
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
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
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Áp dụng')),
        ],
      ),
    );

    if (saved == true) {
      final parsedQty = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? item.qty;
      final parsedPrice = AppFormatters.parseVnd(priceCtrl.text);
      ctrl.updateCartItem(
        index,
        qty: parsedQty,
        customUnitPrice: parsedPrice,
      );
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
          content: Text('Chưa có Nhà cung cấp để ghi nợ nhập hàng. Vui lòng tạo NCC trước hoặc trả đủ 100%.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Cảnh báo nếu bán vượt tồn kho hiện tại
    if (isSale) {
      final overStockItems = ctrl.posCart.where((item) => item.baseDeductionQty > item.product.stockQty).toList();
      if (overStockItems.isNotEmpty) {
        final names = overStockItems
            .map((i) => '• ${i.product.name} (cần ${i.baseDeductionQty}, tồn ${i.product.stockQty} ${i.product.baseUnit})')
            .join('\n');
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('⚠️ Cảnh báo vượt tồn kho'),
            content: Text('Các mặt hàng sau vượt quá số lượng tồn hiện tại:\n\n$names\n\nBạn vẫn muốn tiếp tục xuất đơn?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kiểm tra lại')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade800),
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
      householdId: isSale && resolvedHouseholdId > 0 ? resolvedHouseholdId : null,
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
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isSale
              ? '🎉 Chốt đơn bán thành công! Tồn kho, sổ quỹ & sổ nợ đã được đồng bộ.'
              : '🎉 Nhập kho thành công! Tồn kho & công nợ NCC đã được đồng bộ.',
        ),
        backgroundColor: Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSale = ctrl.posOrderType == 'SALE';
    final selectedHh = ctrl.households.where((h) => h.id == _selectedHouseholdId).firstOrNull;
    final hasShellItems = isSale && ctrl.posCart.any((i) => i.product.trackReturnableShell);

    final willExceedCreditLimit = selectedHh != null &&
        (selectedHh.currentDebt + _debtAmount) > selectedHh.creditLimit;

    // Lọc sản phẩm cho khu vực chọn nhanh
    final pickerSubtree = ctrl.posCategoryFilter != null
        ? ctrl.getCategorySubtreeIds(ctrl.posCategoryFilter)
        : null;
    final pickerProducts = ctrl.products.where((p) {
      if (pickerSubtree != null && !pickerSubtree.contains(p.categoryId)) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!p.name.toLowerCase().contains(q) && !p.sku.toLowerCase().contains(q)) {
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

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Mode Switcher & Quick Product Picker
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: 'SALE',
                      icon: Icon(Icons.point_of_sale, size: 18),
                      label: Text('Bán Hàng', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    ButtonSegment(
                      value: 'PURCHASE',
                      icon: Icon(Icons.move_to_inbox, size: 18),
                      label: Text('Nhập Kho', style: TextStyle(fontWeight: FontWeight.bold)),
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
                const Text('Chọn nhanh hàng hóa vào giỏ:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),

                if (ctrl.products.isEmpty)
                  const Text(
                    'Chưa có mặt hàng nào. Hãy sang tab Danh mục để tạo mặt hàng trước.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  )
                else ...[
                  // Thanh tìm kiếm nhanh + nút Quét mã vạch Camera trên POS
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 40,
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              hintText: 'Tìm nhanh tên hàng hoặc mã SKU...',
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
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onChanged: (v) => setState(() => _searchQuery = v),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 40,
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () async {
                            final code = await showBarcodeScannerDialog(
                              context,
                              title: 'Quét mã vạch thêm vào giỏ',
                            );
                            if (code == null || !mounted) return;
                            final cleanCode = code.trim().toLowerCase();
                            final matched = ctrl.products
                                .where((p) => p.sku.trim().toLowerCase() == cleanCode)
                                .firstOrNull;
                            if (matched != null) {
                              ctrl.addProductToCart(matched);
                              if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('✅ Đã thêm "${matched.name}" vào giỏ hàng!'),
                                  backgroundColor: const Color(0xFF0F766E),
                                  duration: const Duration(seconds: 2),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } else {
                              _searchCtrl.text = code;
                              setState(() => _searchQuery = code);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Không tìm thấy mã "$code" trong kho. Hãy kiểm tra lại SKU sản phẩm.'),
                                  backgroundColor: Colors.orange.shade800,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.qr_code_scanner, size: 18),
                          label: const Text('Quét mã', style: TextStyle(fontSize: 12)),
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
                            label: const Text('Tất cả', style: TextStyle(fontSize: 11)),
                            selected: ctrl.posCategoryFilter == null,
                            onSelected: (_) => ctrl.setPosCategoryFilter(null),
                          ),
                          const SizedBox(width: 6),
                          ...ctrl.categories.where((c) => c.parentId == null).map((c) => Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text('${c.icon} ${c.name}', style: const TextStyle(fontSize: 11)),
                                  selected: ctrl.posCategoryFilter == c.id,
                                  onSelected: (_) => ctrl.setPosCategoryFilter(
                                    ctrl.posCategoryFilter == c.id ? null : c.id,
                                  ),
                                ),
                              )),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (pickerProducts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Không tìm thấy mặt hàng phù hợp.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: pickerProducts.map((p) {
                        final outOfStock = isSale && p.stockQty <= 0;
                        return ActionChip(
                          avatar: Icon(
                            outOfStock ? Icons.warning_amber_rounded : Icons.add_circle_outline,
                            size: 16,
                            color: outOfStock ? Colors.orange : Colors.teal,
                          ),
                          label: Text(
                            '${p.name} • ${AppFormatters.formatVnd(isSale ? p.retailPrice : p.costPrice)}/${p.baseUnit} (Tồn: ${p.stockQty})',
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () {
                            ctrl.addProductToCart(p);
                            if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
                          },
                        );
                      }).toList(),
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Cart Items Card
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
                      '🛒 Giỏ hàng (${ctrl.posCart.length} dòng)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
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
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        'Chưa có hàng trong giỏ. Chọn mặt hàng ở trên để bắt đầu lên đơn.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...List.generate(ctrl.posCart.length, (idx) {
                    final item = ctrl.posCart[idx];
                    final p = item.product;
                    final exceedsStock = isSale && item.baseDeductionQty > p.stockQty;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: exceedsStock
                            ? (isDark ? Colors.orange.shade900.withValues(alpha: 0.25) : Colors.orange.shade50)
                            : (isDark ? const Color(0xFF152238) : Colors.grey.shade50),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: exceedsStock
                              ? Colors.orange
                              : (isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              ),
                              InkWell(
                                onTap: () => _showEditCartItemDialog(idx, item),
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        AppFormatters.formatVnd(item.lineTotal),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? Colors.tealAccent : Colors.teal.shade800,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.edit_outlined, size: 14, color: Colors.grey),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.close, size: 16, color: Colors.red),
                                onPressed: () {
                                  ctrl.updateCartItem(idx, qty: 0);
                                  if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              if (p.hasPackUnit) ...[
                                ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(p.baseUnit, style: const TextStyle(fontSize: 11)),
                                  selected: !item.usePackUnit,
                                  onSelected: (_) {
                                    ctrl.updateCartItem(idx, usePackUnit: false);
                                    if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
                                  },
                                ),
                                const SizedBox(width: 4),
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
                                    if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
                                  },
                                ),
                              ] else
                                Text('ĐVT: ${p.baseUnit}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.remove_circle_outline, size: 20),
                                onPressed: () {
                                  ctrl.updateCartItem(idx, qty: item.qty - 1);
                                  if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
                                },
                              ),
                              InkWell(
                                onTap: () => _showEditCartItemDialog(idx, item),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.add_circle_outline, size: 20, color: Colors.teal),
                                onPressed: () {
                                  ctrl.updateCartItem(idx, qty: item.qty + 1);
                                  if (_selectedHouseholdId == 0) _syncPaidAmountToTotal();
                                },
                              ),
                            ],
                          ),
                          Text(
                            'Đơn giá: ${AppFormatters.formatVnd(item.customUnitPrice)}/${item.unitLabel} • ${isSale ? "Trừ kho" : "Cộng kho"}: ${item.baseDeductionQty} ${p.baseUnit}'
                            '${exceedsStock ? " ⚠️ (Tồn: ${p.stockQty})" : ""}',
                            style: TextStyle(
                              fontSize: 11,
                              color: exceedsStock ? Colors.orange.shade800 : Colors.grey,
                              fontWeight: exceedsStock ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Checkout & Partner Info Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🧾 Thanh Toán & Ghi Sổ Công Nợ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const Divider(),

                if (isSale) ...[
                  DropdownButtonFormField<int>(
                    initialValue: ctrl.households.any((h) => h.id == _selectedHouseholdId) ? _selectedHouseholdId : 0,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Khách hàng / Hộ Gia Đình',
                      prefixIcon: Icon(Icons.family_restroom_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('Khách lẻ (Nợ sẽ tự hỏi tên lập phiếu)')),
                      ...ctrl.households.map((h) => DropdownMenuItem(
                            value: h.id,
                            child: Text(
                              '${h.name} (Nợ: ${AppFormatters.formatVnd(h.currentDebt)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _selectedHouseholdId = v ?? 0;
                        final hh = ctrl.households.where((h) => h.id == _selectedHouseholdId).firstOrNull;
                        _selectedBuyerMember = hh?.members.firstOrNull;
                        if (_selectedHouseholdId == 0) {
                          _syncPaidAmountToTotal();
                        }
                      });
                    },
                  ),
                  if (selectedHh != null) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedHh.members.contains(_selectedBuyerMember)
                          ? _selectedBuyerMember
                          : selectedHh.members.firstOrNull,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Người đại diện trong hộ đi mua',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        isDense: true,
                      ),
                      items: selectedHh.members
                          .map((m) => DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis)))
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
                        style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                      ),
                    )
                  else
                    DropdownButtonFormField<int>(
                      initialValue: validSupplierId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Chọn Nhà cung cấp nhập hàng',
                        prefixIcon: Icon(Icons.local_shipping_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        isDense: true,
                      ),
                      items: ctrl.suppliers
                          .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedSupplierId = v),
                    ),
                ],

                if (hasShellItems) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.indigo.shade900.withValues(alpha: 0.3) : Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.indigo.shade200),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('🍾 Biến động vỏ két/bình:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              Text('Số dương = giao thêm vỏ, số âm = khách trả lại vỏ', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => setState(() => _containerOwedDelta--),
                        ),
                        Text('$_containerOwedDelta', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline, color: Colors.indigo),
                          onPressed: () => setState(() => _containerOwedDelta++),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // Chiết khấu & Tổng tiền
                Row(
                  children: [
                    const Expanded(child: Text('Tạm tính:', style: TextStyle(fontSize: 13))),
                    Text(AppFormatters.formatVnd(ctrl.posSubtotal), style: const TextStyle(fontWeight: FontWeight.bold)),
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
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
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
                    color: isDark ? Colors.teal.shade900.withValues(alpha: 0.4) : const Color(0xFFCCFBF1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('KHÁCH CẦN TRẢ:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(
                        AppFormatters.formatVnd(_finalTotal),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                          color: isDark ? Colors.tealAccent : const Color(0xFF0F766E),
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
                    labelText: isSale ? 'Tiền khách trả ngay' : 'Tiền trả ngay cho NCC',
                    prefixIcon: const Icon(Icons.payments_outlined, size: 18),
                    suffixText: 'VNĐ',
                    suffixStyle: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.tealAccent : Colors.teal.shade800,
                      fontSize: 12,
                    ),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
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
                      label: const Text('Trả đủ 100%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      backgroundColor: isDark ? Colors.teal.shade800 : Colors.teal.shade100,
                      onPressed: () => setState(() => _syncPaidAmountToTotal()),
                    ),
                    ActionChip(
                      label: const Text('Ghi nợ 100% (0đ)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      backgroundColor: isDark ? Colors.red.shade900 : Colors.red.shade50,
                      onPressed: () => setState(() => _paidCtrl.text = '0'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                QuickAmountChips(
                  amounts: const [50000, 100000, 200000, 500000],
                  onSelectAmount: (amt) => setState(() => _paidCtrl.text = CurrencyInputFormatter.format(amt)),
                ),
                const SizedBox(height: 10),

                // Tiền thừa trả khách
                if (_changeDue > 0)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.green.shade900.withValues(alpha: 0.35) : Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade400),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '💵 Tiền thừa trả khách:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.greenAccent : Colors.green.shade800,
                          ),
                        ),
                        Text(
                          AppFormatters.formatVnd(_changeDue),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: isDark ? Colors.greenAccent : Colors.green.shade800,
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
                      color: isDark ? Colors.red.shade900.withValues(alpha: 0.3) : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isSale ? '📝 Số tiền ghi vào Sổ Nợ:' : '📝 Số tiền ghi Nợ Phải Trả NCC:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.redAccent : Colors.red.shade800,
                              ),
                            ),
                            Text(
                              AppFormatters.formatVnd(_debtAmount),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.redAccent : Colors.red.shade700,
                              ),
                            ),
                          ],
                        ),
                        if (isSale && _selectedHouseholdId == 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '💡 Bấm "HOÀN TẤT" sẽ mở nhanh ô nhập tên khách để tự tạo phiếu nợ ngay.',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.orangeAccent : Colors.deepOrange.shade800,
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
                          const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'CẢNH BÁO: Tổng nợ mới (${AppFormatters.formatVnd(selectedHh.currentDebt + _debtAmount)}) sẽ vượt hạn mức nợ (${AppFormatters.formatVnd(selectedHh.creditLimit)})!',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.orange),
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
                  segments: const [
                    ButtonSegment(value: 'CASH', icon: Icon(Icons.payments_outlined, size: 16), label: Text('Tiền mặt')),
                    ButtonSegment(value: 'BANK', icon: Icon(Icons.qr_code, size: 16), label: Text('Chuyển khoản')),
                  ],
                  selected: {_paymentMethod},
                  onSelectionChanged: (v) => setState(() => _paymentMethod = v.first),
                ),
                const SizedBox(height: 10),

                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú đơn hàng',
                    prefixIcon: Icon(Icons.note_outlined, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 14),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: (ctrl.posCart.isEmpty || _isSubmitting) ? null : _handleSubmit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: Text(
                      _isSubmitting
                          ? 'ĐANG LƯU ĐƠN HÀNG...'
                          : (isSale ? 'HOÀN TẤT & LƯU SỔ NGAY' : 'XÁC NHẬN NHẬP KHO'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
