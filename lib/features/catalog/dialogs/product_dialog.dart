import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/barcode_scanner_dialog.dart';

void showProductDialog(
  BuildContext context,
  BusinessController ctrl, {
  ProductModel? editProduct,
}) {
  showDialog(
    context: context,
    builder: (_) => _ProductDialog(ctrl: ctrl, editProduct: editProduct),
  );
}

class _ProductDialog extends StatefulWidget {
  final BusinessController ctrl;
  final ProductModel? editProduct;

  const _ProductDialog({required this.ctrl, this.editProduct});

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  static const _commonUnits = ['Cái', 'Kg', 'Lon', 'Chai', 'Hộp', 'Gói', 'Bao', 'Thùng', 'Két', 'Bình'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _minStockCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _retailCtrl;
  late final TextEditingController _packNameCtrl;
  late final TextEditingController _packRatioCtrl;
  late final TextEditingController _packPriceCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _expiryCtrl;

  late bool _enablePackUnit;
  late String _conversionMode;
  late bool _trackShell;
  late int _selectedCatId;
  late int _selectedSupId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editProduct;
    final ctrl = widget.ctrl;

    _nameCtrl = TextEditingController(text: edit?.name ?? '');
    _skuCtrl = TextEditingController(text: edit?.sku ?? '');
    _unitCtrl = TextEditingController(text: edit?.baseUnit ?? 'Cái');
    _stockCtrl = TextEditingController(text: (edit?.stockQty ?? 0).toString());
    _minStockCtrl = TextEditingController(text: (edit?.minStock ?? 5).toString());
    _costCtrl = TextEditingController(
      text: edit != null && edit.costPrice > 0 ? CurrencyInputFormatter.format(edit.costPrice) : '0',
    );
    _retailCtrl = TextEditingController(
      text: edit != null && edit.retailPrice > 0 ? CurrencyInputFormatter.format(edit.retailPrice) : '0',
    );

    _enablePackUnit = edit != null && edit.packUnitName.trim().isNotEmpty;
    _conversionMode = 'PACK_IS_LARGER';
    String initialRatioText = '';
    if (edit != null && edit.packRate > 0 && edit.packUnitName.trim().isNotEmpty) {
      if (edit.packRate < 1.0) {
        _conversionMode = 'BASE_IS_LARGER';
        final r = 1.0 / edit.packRate;
        initialRatioText = r % 1 == 0 ? r.toInt().toString() : r.toStringAsFixed(2);
      } else {
        _conversionMode = 'PACK_IS_LARGER';
        final r = edit.packRate;
        initialRatioText = r % 1 == 0 ? r.toInt().toString() : r.toString();
      }
    }

    _packNameCtrl = TextEditingController(text: edit?.packUnitName ?? '');
    _packRatioCtrl = TextEditingController(text: initialRatioText);
    _packPriceCtrl = TextEditingController(
      text: (edit != null && edit.packPrice > 0) ? CurrencyInputFormatter.format(edit.packPrice) : '',
    );
    _noteCtrl = TextEditingController(text: edit?.specNote ?? '');
    _expiryCtrl = TextEditingController(text: edit?.expiryDate ?? '');
    _trackShell = edit?.trackReturnableShell ?? false;

    // Chuẩn hóa ID danh mục & NCC trước khi build để state luôn khớp dropdown
    final rawCatId = edit?.categoryId ?? ctrl.selectedCategoryId ?? 0;
    if (ctrl.categories.any((c) => c.id == rawCatId)) {
      _selectedCatId = rawCatId;
    } else if (ctrl.categories.isNotEmpty) {
      _selectedCatId = ctrl.categories.first.id;
    } else {
      _selectedCatId = 0;
    }

    final rawSupId = edit?.primarySupplierId ?? ctrl.selectedSupplierId ?? 0;
    if (ctrl.suppliers.any((s) => s.id == rawSupId)) {
      _selectedSupId = rawSupId;
    } else if (ctrl.suppliers.isNotEmpty) {
      _selectedSupId = ctrl.suppliers.first.id;
    } else {
      _selectedSupId = 0;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _unitCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _costCtrl.dispose();
    _retailCtrl.dispose();
    _packNameCtrl.dispose();
    _packRatioCtrl.dispose();
    _packPriceCtrl.dispose();
    _noteCtrl.dispose();
    _expiryCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    double calculatedPackRate = 1.0;
    String resolvedPackName = '';
    int resolvedPackPrice = 0;

    if (_enablePackUnit && _packNameCtrl.text.trim().isNotEmpty) {
      resolvedPackName = _packNameCtrl.text.trim();
      resolvedPackPrice = AppFormatters.parseVnd(_packPriceCtrl.text);
      final inputRatio = double.tryParse(_packRatioCtrl.text.trim().replaceAll(',', '.')) ?? 1.0;
      if (_conversionMode == 'BASE_IS_LARGER') {
        calculatedPackRate = inputRatio > 0 ? (1.0 / inputRatio) : 1.0;
      } else {
        calculatedPackRate = inputRatio > 0 ? inputRatio : 1.0;
      }
    }

    // Giữ lại các NCC phụ hiện có khi sửa sản phẩm
    final mergedSupIds = <int>{
      ...?widget.editProduct?.supplierIds,
      if (_selectedSupId > 0) _selectedSupId,
    }.toList();

    final name = _nameCtrl.text.trim();
    final err = await widget.ctrl.saveProduct(
      editId: widget.editProduct?.id,
      name: name,
      sku: _skuCtrl.text.trim(),
      categoryId: _selectedCatId,
      primarySupplierId: _selectedSupId,
      supplierIds: mergedSupIds,
      baseUnit: _unitCtrl.text.trim().isEmpty ? 'Cái' : _unitCtrl.text.trim(),
      stockQty: double.tryParse(_stockCtrl.text.trim().replaceAll(',', '.')) ?? 0,
      minStock: double.tryParse(_minStockCtrl.text.trim().replaceAll(',', '.')) ?? 5,
      costPrice: AppFormatters.parseVnd(_costCtrl.text),
      retailPrice: AppFormatters.parseVnd(_retailCtrl.text),
      packUnitName: resolvedPackName,
      packRate: calculatedPackRate,
      packPrice: resolvedPackPrice,
      trackReturnableShell: _trackShell,
      specNote: _noteCtrl.text.trim(),
      expiryDate: _expiryCtrl.text.trim().isEmpty ? null : _expiryCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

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

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã lưu mặt hàng: $name'),
        backgroundColor: Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ctrl = widget.ctrl;
    final currentCost = AppFormatters.parseVnd(_costCtrl.text);
    final currentRetail = AppFormatters.parseVnd(_retailCtrl.text);
    final profit = currentRetail - currentCost;
    final profitMargin = currentRetail > 0 ? (profit / currentRetail * 100).toStringAsFixed(1) : '0';

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: isDark ? Colors.teal.shade900 : Colors.teal.shade100,
            child: Icon(Icons.inventory_2, color: isDark ? Colors.tealAccent : Colors.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.editProduct != null ? 'Sửa Mặt Hàng' : 'Thêm Mặt Hàng Mới',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tên SP
                TextFormField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Tên mặt hàng *',
                    hintText: 'VD: Nước ngọt Coca Cola 330ml, Gạo ST25...',
                    prefixIcon: const Icon(Icons.shopping_bag_outlined),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    suffixIcon: _nameCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => setState(() => _nameCtrl.clear()),
                          )
                        : null,
                  ),
                  validator: (v) => Validators.required(v, 'Vui lòng nhập tên mặt hàng'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),

                // SKU & Quét mã vạch Camera / Tự sinh mã
                TextFormField(
                  controller: _skuCtrl,
                  decoration: InputDecoration(
                    labelText: 'Mã SKU / Mã vạch (Barcode)',
                    hintText: 'VD: 8934588012228 hoặc SP-01...',
                    prefixIcon: const Icon(Icons.qr_code),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Quét mã vạch bằng Camera',
                          icon: const Icon(Icons.qr_code_scanner, color: Color(0xFF0F766E)),
                          onPressed: () async {
                            final scanned = await showBarcodeScannerDialog(context);
                            if (scanned != null && mounted) {
                              setState(() => _skuCtrl.text = scanned);
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Tự tạo mã ngẫu nhiên',
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          onPressed: () {
                            final auto = 'SP${DateTime.now().millisecondsSinceEpoch % 100000}';
                            setState(() => _skuCtrl.text = auto);
                          },
                        ),
                      ],
                    ),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
                const SizedBox(height: 12),

                // Danh mục & Nhà cung cấp
                if (ctrl.categories.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    initialValue: _selectedCatId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Thuộc Danh mục *',
                      prefixIcon: Icon(Icons.category_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                    items: ctrl.categories
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(ctrl.getCategoryDepthLabel(c), overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedCatId = v ?? _selectedCatId),
                  ),
                  const SizedBox(height: 12),
                ],

                if (ctrl.suppliers.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    initialValue: _selectedSupId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Nhà cung cấp chính',
                      prefixIcon: Icon(Icons.local_shipping_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                    items: [
                      const DropdownMenuItem<int>(value: 0, child: Text('-- Không gán NCC --')),
                      ...ctrl.suppliers.map((s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(s.name, overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) => setState(() => _selectedSupId = v ?? 0),
                  ),
                  const SizedBox(height: 12),
                ],

                // Đơn vị gốc, Tồn kho & Ngưỡng cảnh báo
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: TextFormField(
                        controller: _unitCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Đơn vị gốc *',
                          hintText: 'Cái, Kg...',
                          prefixIcon: Icon(Icons.straighten),
                          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        ),
                        validator: (v) => Validators.required(v, 'Nhập đơn vị'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _stockCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Tồn kho *',
                          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        ),
                        validator: (v) => Validators.nonNegativeNumber(v, 'Không âm'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _minStockCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Cảnh báo ≤',
                          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        ),
                        validator: (v) => Validators.nonNegativeNumber(v, 'Không âm'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 4,
                  children: _commonUnits.map((u) {
                    return ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(u, style: const TextStyle(fontSize: 11)),
                      selected: _unitCtrl.text == u,
                      onSelected: (_) => setState(() => _unitCtrl.text = u),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // GIÁ NHẬP & GIÁ BÁN (Ẩn giá vốn với tài khoản Người bán)
                Text(
                  ctrl.isOwner ? '💰 Giá Vốn & Giá Bán Lẻ' : '💰 Giá Bán Lẻ',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (ctrl.isOwner) ...[
                      Expanded(
                        child: TextFormField(
                          controller: _costCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            CurrencyInputFormatter(),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Giá nhập vốn',
                            suffixText: 'VNĐ',
                            suffixStyle: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white70 : Colors.grey.shade700,
                              fontSize: 12,
                            ),
                            border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                          ),
                          validator: (v) => Validators.nonNegativeCurrency(v, 'Giá không hợp lệ'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: TextFormField(
                        controller: _retailCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          CurrencyInputFormatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Giá bán lẻ *',
                          suffixText: 'VNĐ',
                          suffixStyle: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.tealAccent : Colors.teal.shade800,
                            fontSize: 12,
                          ),
                          border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        ),
                        validator: (v) => Validators.nonNegativeCurrency(v, 'Giá không hợp lệ'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),

                if (ctrl.isOwner && currentRetail > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: profit >= 0
                          ? (isDark ? Colors.green.shade900.withValues(alpha: 0.35) : Colors.green.shade50)
                          : (isDark ? Colors.red.shade900.withValues(alpha: 0.35) : Colors.red.shade50),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: profit >= 0
                            ? (isDark ? Colors.green.shade700 : Colors.green.shade200)
                            : (isDark ? Colors.red.shade700 : Colors.red.shade200),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          profit >= 0 ? Icons.trending_up : Icons.warning_amber_rounded,
                          size: 16,
                          color: profit >= 0
                              ? (isDark ? Colors.greenAccent : Colors.green.shade700)
                              : (isDark ? Colors.redAccent : Colors.red.shade700),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            profit >= 0
                                ? 'Lãi dự kiến: ${AppFormatters.formatVnd(profit)} / ${_unitCtrl.text.isEmpty ? "ĐV" : _unitCtrl.text} ($profitMargin%)'
                                : 'Cảnh báo: Giá bán đang thấp hơn giá vốn (${AppFormatters.formatVnd(profit)})!',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: profit >= 0
                                  ? (isDark ? Colors.greenAccent : Colors.green.shade800)
                                  : (isDark ? Colors.redAccent : Colors.red.shade800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // QUY ĐỔI ĐƠN VỊ THỨ 2 (TÙY CHỌN — HỖ TRỢ DARK MODE)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _enablePackUnit
                        ? (isDark ? Colors.teal.shade900.withValues(alpha: 0.25) : const Color(0xFFF0FDFA))
                        : (isDark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : Colors.grey.shade50),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _enablePackUnit
                          ? Colors.teal.withValues(alpha: 0.5)
                          : (isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '📦 Bán theo đơn vị thứ 2 / Quy đổi (Tùy chọn)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        subtitle: const Text(
                          'Bật nếu bán thêm đơn vị khác (VD: Thùng ↔ Lốc, Bao ↔ Kg)',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        value: _enablePackUnit,
                        onChanged: (val) {
                          setState(() {
                            _enablePackUnit = val;
                            if (!val) {
                              _packNameCtrl.clear();
                              _packRatioCtrl.clear();
                              _packPriceCtrl.clear();
                            }
                          });
                        },
                      ),
                      if (_enablePackUnit) ...[
                        const Divider(height: 16),
                        TextFormField(
                          controller: _packNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tên đơn vị phụ *',
                            hintText: 'VD: Thùng, Két, Lốc, Hộp, Gói...',
                            isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                          ),
                          validator: (v) {
                            if (!_enablePackUnit) return null;
                            return Validators.required(v, 'Vui lòng nhập tên đơn vị phụ');
                          },
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 12),

                        const Text(
                          'Chọn chiều quy đổi phù hợp:',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<String>(
                            showSelectedIcon: false,
                            style: ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              textStyle: WidgetStateProperty.all(
                                const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                            segments: [
                              ButtonSegment(
                                value: 'PACK_IS_LARGER',
                                label: Text(
                                  '1 ${_packNameCtrl.text.isEmpty ? "ĐV phụ" : _packNameCtrl.text} > ${_unitCtrl.text.isEmpty ? "ĐV gốc" : _unitCtrl.text}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ButtonSegment(
                                value: 'BASE_IS_LARGER',
                                label: Text(
                                  '1 ${_unitCtrl.text.isEmpty ? "ĐV gốc" : _unitCtrl.text} > ${_packNameCtrl.text.isEmpty ? "ĐV phụ" : _packNameCtrl.text}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            selected: {_conversionMode},
                            onSelectionChanged: (val) => setState(() => _conversionMode = val.first),
                          ),
                        ),
                        const SizedBox(height: 12),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _packRatioCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  labelText: _conversionMode == 'BASE_IS_LARGER'
                                      ? '1 ${_unitCtrl.text.isEmpty ? "ĐV gốc" : _unitCtrl.text} = ? ${_packNameCtrl.text.isEmpty ? "ĐV phụ" : _packNameCtrl.text}'
                                      : '1 ${_packNameCtrl.text.isEmpty ? "ĐV phụ" : _packNameCtrl.text} = ? ${_unitCtrl.text.isEmpty ? "ĐV gốc" : _unitCtrl.text}',
                                  hintText: 'VD: 4, 6, 24...',
                                  isDense: true,
                                  border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                                ),
                                validator: (v) {
                                  if (!_enablePackUnit) return null;
                                  if (v == null || v.trim().isEmpty) return 'Nhập số quy đổi';
                                  final r = double.tryParse(v.trim().replaceAll(',', '.'));
                                  if (r == null || r <= 0) return 'Hệ số phải > 0';
                                  return null;
                                },
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: _packPriceCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  CurrencyInputFormatter(),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Giá bán / ${_packNameCtrl.text.isEmpty ? "ĐV phụ" : _packNameCtrl.text}',
                                  suffixText: 'VNĐ',
                                  isDense: true,
                                  border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                                ),
                                validator: (v) {
                                  if (!_enablePackUnit) return null;
                                  return Validators.nonNegativeCurrency(v, 'Giá không hợp lệ');
                                },
                              ),
                            ),
                          ],
                        ),

                        if (_packRatioCtrl.text.isNotEmpty &&
                            double.tryParse(_packRatioCtrl.text.trim().replaceAll(',', '.')) != null) ...[
                          const SizedBox(height: 8),
                          Builder(builder: (ctx) {
                            final ratio = double.tryParse(_packRatioCtrl.text.trim().replaceAll(',', '.')) ?? 1.0;
                            final bUnit = _unitCtrl.text.isEmpty ? 'ĐV gốc' : _unitCtrl.text;
                            final pUnit = _packNameCtrl.text.isEmpty ? 'ĐV phụ' : _packNameCtrl.text;
                            final ratioLabel = ratio % 1 == 0 ? ratio.toInt().toString() : ratio.toString();
                            final String formulaExplanation;
                            if (_conversionMode == 'BASE_IS_LARGER') {
                              final deduction = ratio > 0 ? (1.0 / ratio) : 1.0;
                              final cleanDeduction =
                                  deduction.toStringAsFixed(deduction.truncateToDouble() == deduction ? 0 : 3);
                              formulaExplanation =
                                  '💡 1 $bUnit = $ratioLabel $pUnit. Bán 1 $pUnit sẽ trừ $cleanDeduction $bUnit trong kho.';
                            } else {
                              formulaExplanation =
                                  '💡 1 $pUnit = $ratioLabel $bUnit. Bán 1 $pUnit sẽ trừ $ratioLabel $bUnit trong kho.';
                            }
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.blue.shade900.withValues(alpha: 0.35) : Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark ? Colors.blue.shade700 : Colors.blue.shade200,
                                ),
                              ),
                              child: Text(
                                formulaExplanation,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? Colors.lightBlueAccent : Colors.blue.shade900,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Quản lý vỏ bình / két bao bì hoàn trả',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Theo dõi nợ vỏ két bia, bình nước ngọt với khách hàng',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  value: _trackShell,
                  onChanged: (v) => setState(() => _trackShell = v),
                ),
                const SizedBox(height: 6),

                // Hạn sử dụng (HSD - tùy chọn)
                TextFormField(
                  controller: _expiryCtrl,
                  readOnly: true,
                  decoration: InputDecoration(
                    labelText: '📅 Hạn sử dụng / HSD (Tùy chọn)',
                    hintText: 'Chọn ngày hết hạn để nhận cảnh báo trước 30 ngày',
                    prefixIcon: const Icon(Icons.event_available_outlined),
                    suffixIcon: _expiryCtrl.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Xóa ngày HSD',
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => setState(() => _expiryCtrl.clear()),
                          )
                        : const Icon(Icons.calendar_month, size: 18),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  onTap: () async {
                    final initial = DateTime.tryParse(_expiryCtrl.text) ??
                        DateTime.now().add(const Duration(days: 180));
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: initial,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null && mounted) {
                      final iso =
                          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                      setState(() => _expiryCtrl.text = iso);
                    }
                  },
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú / Quy cách chi tiết',
                    hintText: 'VD: 24 lon x 330ml, HSD 12 tháng...',
                    prefixIcon: Icon(Icons.notes_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton.icon(
          icon: _isSaving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.check, size: 18),
          onPressed: _isSaving ? null : _handleSave,
          label: Text(_isSaving ? 'Đang lưu...' : 'Lưu Mặt Hàng'),
        ),
      ],
    );
  }
}
