import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/quick_amount_chips.dart';

void showManualCashModal(BuildContext context, BusinessController ctrl, String flow) {
  showDialog(
    context: context,
    builder: (_) => _ManualCashDialog(ctrl: ctrl, flow: flow),
  );
}

class _ManualCashDialog extends StatefulWidget {
  final BusinessController ctrl;
  final String flow;

  const _ManualCashDialog({required this.ctrl, required this.flow});

  @override
  State<_ManualCashDialog> createState() => _ManualCashDialogState();
}

class _ManualCashDialogState extends State<_ManualCashDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  String _method = 'CASH';
  late String _category;
  int? _selectedSupId;
  bool _isSaving = false;

  bool get _isIncome => widget.flow == 'IN';

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(text: CurrencyInputFormatter.format(500000));
    _noteCtrl = TextEditingController();
    _category = _isIncome ? 'OTHER_IN' : 'OPERATING_EXPENSE';
    _selectedSupId = widget.ctrl.suppliers.isNotEmpty ? widget.ctrl.suppliers.first.id : null;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final amt = AppFormatters.parseVnd(_amountCtrl.text);
    final err = await widget.ctrl.addManualCashTransaction(
      flow: widget.flow,
      category: _category,
      amount: amt,
      method: _method,
      note: _noteCtrl.text.trim(),
      supplierId: _category == 'SUPPLIER_DEBT_PAY' ? _selectedSupId : null,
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
        content: Text('Đã ghi sổ quỹ: ${_isIncome ? '+' : '-'}${AppFormatters.formatVnd(amt)}'),
        backgroundColor: _isIncome ? Colors.green.shade800 : Colors.red.shade800,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ctrl = widget.ctrl;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: _isIncome
                ? (isDark ? Colors.green.shade900 : Colors.green.shade100)
                : (isDark ? Colors.red.shade900 : Colors.red.shade100),
            child: Icon(
              _isIncome ? Icons.arrow_downward : Icons.arrow_upward,
              color: _isIncome
                  ? (isDark ? Colors.green.shade200 : Colors.green.shade800)
                  : (isDark ? Colors.red.shade200 : Colors.red.shade800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isIncome ? 'Lập Phiếu Thu Quỹ' : 'Lập Phiếu Chi Quỹ',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  _isIncome ? 'Ghi nhận dòng tiền VÀO' : 'Ghi nhận dòng tiền RA',
                  style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_isIncome && ctrl.suppliers.isNotEmpty) ...[
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 'OPERATING_EXPENSE',
                        label: Text('Chi phí vận hành', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: 'SUPPLIER_DEBT_PAY',
                        label: Text('Trả nợ NCC', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                    selected: {_category},
                    onSelectionChanged: (v) => setState(() => _category = v.first),
                  ),
                  const SizedBox(height: 12),
                  if (_category == 'SUPPLIER_DEBT_PAY') ...[
                    DropdownButtonFormField<int>(
                      initialValue: ctrl.suppliers.any((s) => s.id == _selectedSupId)
                          ? _selectedSupId
                          : ctrl.suppliers.first.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Chọn Nhà cung cấp cần trả nợ',
                        prefixIcon: Icon(Icons.local_shipping_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                      ),
                      items: ctrl.suppliers.map((s) {
                        return DropdownMenuItem(
                          value: s.id,
                          child: Text(
                            '${s.name} (Nợ: ${AppFormatters.formatVnd(s.payableDebt)})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      validator: (v) => v == null ? 'Vui lòng chọn nhà cung cấp' : null,
                      onChanged: (v) => setState(() => _selectedSupId = v),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],

                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  decoration: InputDecoration(
                    labelText: _isIncome ? 'Số tiền thu vào *' : 'Số tiền chi ra *',
                    prefixIcon: const Icon(Icons.attach_money),
                    suffixText: 'VNĐ',
                    suffixStyle: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _isIncome
                          ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
                          : (isDark ? Colors.red.shade300 : Colors.red.shade800),
                    ),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  validator: (v) => Validators.positiveCurrency(v, 'Vui lòng nhập số tiền hợp lệ (> 0đ)'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),

                QuickAmountChips(
                  amounts: const [50000, 100000, 200000, 500000, 1000000, 2000000, 5000000],
                  onSelectAmount: (amt) => setState(() => _amountCtrl.text = CurrencyInputFormatter.format(amt)),
                ),
                const SizedBox(height: 14),

                const Text('Nguồn tiền / Hình thức:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: 'CASH',
                      icon: Icon(Icons.payments_outlined, size: 16),
                      label: Text('Tiền mặt', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                    ButtonSegment(
                      value: 'BANK',
                      icon: Icon(Icons.account_balance_outlined, size: 16),
                      label: Text('Chuyển khoản', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                  selected: {_method},
                  onSelectionChanged: (v) => setState(() => _method = v.first),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _noteCtrl,
                  decoration: InputDecoration(
                    labelText: 'Diễn giải lý do chi tiết *',
                    hintText: _isIncome
                        ? 'VD: Bán bao bì ve chai, thu tiền điện...'
                        : 'VD: Mua túi bóng, trả tiền điện tháng 5...',
                    prefixIcon: const Icon(Icons.edit_note_outlined),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  validator: (v) => Validators.required(v, 'Vui lòng nhập diễn giải lý do'),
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
          style: FilledButton.styleFrom(
            backgroundColor: _isIncome ? Colors.green.shade700 : Colors.red.shade700,
          ),
          icon: _isSaving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.check, size: 18),
          onPressed: _isSaving ? null : _handleSave,
          label: Text(_isSaving ? 'Đang lưu...' : (_isIncome ? 'Ghi Thu Sổ Quỹ' : 'Ghi Chi Sổ Quỹ')),
        ),
      ],
    );
  }
}
