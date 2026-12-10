import 'package:flutter/material.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';

/// Hộp thoại tạo nhanh khách hàng / phiếu ghi nợ ngay trên màn hình POS khi khách lẻ trả thiếu
Future<HouseholdModel?> showQuickDebtCustomerDialog(
  BuildContext context,
  BusinessController ctrl, {
  required int totalAmount,
  required int paidAmount,
  required int debtAmount,
  int containerOwedDelta = 0,
}) {
  return showDialog<HouseholdModel>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _QuickDebtCustomerDialog(
      ctrl: ctrl,
      totalAmount: totalAmount,
      paidAmount: paidAmount,
      debtAmount: debtAmount,
      containerOwedDelta: containerOwedDelta,
    ),
  );
}

class _QuickDebtCustomerDialog extends StatefulWidget {
  final BusinessController ctrl;
  final int totalAmount;
  final int paidAmount;
  final int debtAmount;
  final int containerOwedDelta;

  const _QuickDebtCustomerDialog({
    required this.ctrl,
    required this.totalAmount,
    required this.paidAmount,
    required this.debtAmount,
    required this.containerOwedDelta,
  });

  @override
  State<_QuickDebtCustomerDialog> createState() => _QuickDebtCustomerDialogState();
}

class _QuickDebtCustomerDialogState extends State<_QuickDebtCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();

  bool _useExisting = false;
  int? _existingHhId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.ctrl.households.isNotEmpty) {
      _existingHhId = widget.ctrl.households.first.id;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    if (_isSaving) return;

    if (_useExisting && _existingHhId != null) {
      final hh = widget.ctrl.households.where((h) => h.id == _existingHhId).firstOrNull;
      if (hh != null) {
        Navigator.pop(context, hh);
      }
      return;
    }

    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final name = _nameCtrl.text.trim();
    // Khởi tạo dư nợ = 0 vì đơn POS ngay sau đây sẽ tự động ghi nhận chính xác khoản nợ + lịch sử mua hàng
    final err = await widget.ctrl.saveHousehold(
      name: name,
      headName: name,
      phone: _phoneCtrl.text.trim(),
      address: _addrCtrl.text.trim(),
      creditLimit: 20000000,
      initDebt: 0,
      initContainerOwed: 0,
      extraMembers: const [],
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

    final created = widget.ctrl.households
            .where((h) => h.id == widget.ctrl.selectedHouseholdId)
            .firstOrNull ??
        widget.ctrl.households.firstOrNull;
    Navigator.pop(context, created);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasExistingHouseholds = widget.ctrl.households.isNotEmpty;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: isDark ? Colors.deepOrange.shade900 : Colors.orange.shade100,
            child: Icon(
              Icons.receipt_long_outlined,
              color: isDark ? Colors.orangeAccent : Colors.deepOrange,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Lập Phiếu Ghi Nợ Ngay',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Tóm tắt khoản nợ phát sinh
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? Colors.red.shade900.withValues(alpha: 0.25) : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade300),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Tổng đơn hàng:', style: TextStyle(fontSize: 12)),
                        Text(AppFormatters.formatVnd(widget.totalAmount), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Khách trả ngay:', style: TextStyle(fontSize: 12)),
                        Text(AppFormatters.formatVnd(widget.paidAmount), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal)),
                      ],
                    ),
                    const Divider(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Số tiền ghi nợ:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        Text(
                          AppFormatters.formatVnd(widget.debtAmount),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: isDark ? Colors.redAccent : Colors.red.shade700,
                          ),
                        ),
                      ],
                    ),
                    if (widget.containerOwedDelta > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Vỏ bình/két giữ thêm:', style: TextStyle(fontSize: 12)),
                            Text('+${widget.containerOwedDelta} vỏ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (hasExistingHouseholds) ...[
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  segments: const [
                    ButtonSegment(value: false, label: Text('+ Khách nợ mới')),
                    ButtonSegment(value: true, label: Text('Chọn hộ có sẵn')),
                  ],
                  selected: {_useExisting},
                  onSelectionChanged: (v) => setState(() => _useExisting = v.first),
                ),
                const SizedBox(height: 12),
              ],

              if (_useExisting && hasExistingHouseholds)
                DropdownButtonFormField<int>(
                  initialValue: widget.ctrl.households.any((h) => h.id == _existingHhId)
                      ? _existingHhId
                      : widget.ctrl.households.first.id,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Chọn Hộ Gia Đình ghi nợ',
                    prefixIcon: Icon(Icons.family_restroom_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  items: widget.ctrl.households
                      .map((h) => DropdownMenuItem(
                            value: h.id,
                            child: Text(
                              '${h.name} (Đang nợ: ${AppFormatters.formatVnd(h.currentDebt)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _existingHhId = v),
                )
              else
                Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Tên khách hàng / Hộ ghi nợ *',
                          hintText: 'VD: Cô Lan, Chú Hùng xóm trên...',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        ),
                        validator: (v) => Validators.required(v, 'Vui lòng nhập tên khách hàng ghi nợ'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Số điện thoại (tùy chọn — nhắc nợ Zalo)',
                          hintText: 'VD: 0912345678',
                          prefixIcon: Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        ),
                        validator: Validators.phone,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _addrCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Địa chỉ / Ghi chú (tùy chọn)',
                          hintText: 'VD: Nhà gần ngã tư...',
                          prefixIcon: Icon(Icons.location_on_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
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
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.check_circle_outline, size: 18),
          onPressed: _isSaving ? null : _handleConfirm,
          label: Text(_isSaving ? 'Đang tạo...' : 'Lưu Phiếu Nợ & Chốt Đơn'),
        ),
      ],
    );
  }
}
