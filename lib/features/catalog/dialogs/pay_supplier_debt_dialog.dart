import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/quick_amount_chips.dart';

void showPaySupplierDebtDialog(
  BuildContext context,
  BusinessController ctrl,
  SupplierModel supplier,
) {
  showDialog(
    context: context,
    builder: (_) => _PaySupplierDebtDialog(ctrl: ctrl, supplier: supplier),
  );
}

class _PaySupplierDebtDialog extends StatefulWidget {
  final BusinessController ctrl;
  final SupplierModel supplier;

  const _PaySupplierDebtDialog({
    required this.ctrl,
    required this.supplier,
  });

  @override
  State<_PaySupplierDebtDialog> createState() => _PaySupplierDebtDialogState();
}

class _PaySupplierDebtDialogState extends State<_PaySupplierDebtDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  final TextEditingController _noteCtrl = TextEditingController();
  String _method = 'CASH';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: widget.supplier.payableDebt > 0
          ? CurrencyInputFormatter.format(widget.supplier.payableDebt)
          : '',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final amount = AppFormatters.parseVnd(_amountCtrl.text);
    if (amount <= 0) return;

    setState(() => _isSaving = true);
    final err = await widget.ctrl.addManualCashTransaction(
      flow: 'OUT',
      category: 'SUPPLIER_DEBT_PAY',
      amount: amount,
      method: _method,
      note: _noteCtrl.text.trim().isEmpty
          ? 'Trả nợ tiền hàng cho ${widget.supplier.name}'
          : _noteCtrl.text.trim(),
      supplierId: widget.supplier.id,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: context.appColors.danger,
        ),
      );
      return;
    }

    Navigator.pop(context);
    final offlineNotice = widget.ctrl.lastOfflineQueuedNotice;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          offlineNotice ??
              'Đã ghi nhận trả nợ ${AppFormatters.formatVnd(amount)} cho ${widget.supplier.name}!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.appColors;
    final debt = widget.supplier.payableDebt;

    return AlertDialog(
      title: Text('Trả nợ NCC: ${widget.supplier.name}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: semantic.warningBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: semantic.warning.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Công nợ hiện tại',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        AppFormatters.formatVnd(debt),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: semantic.warning,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Số tiền trả *',
                    suffixText: 'VNĐ',
                    prefixIcon: Icon(Icons.payments_outlined),
                  ),
                  validator: (v) {
                    final amt = AppFormatters.parseVnd(v ?? '');
                    if (amt <= 0) return 'Vui lòng nhập số tiền lớn hơn 0';
                    if (debt > 0 && amt > debt) {
                      return 'Không vượt quá công nợ hiện tại (${AppFormatters.formatVnd(debt)})';
                    }
                    return null;
                  },
                ),
                if (debt > 0) ...[
                  const SizedBox(height: 8),
                  QuickAmountChips(
                    amounts: {
                      if (debt >= 500000) 500000,
                      if (debt >= 1000000) 1000000,
                      if (debt >= 2000000) 2000000,
                      debt,
                    }.toList()..sort(),
                    onSelectAmount: (amt) => setState(
                      () => _amountCtrl.text = CurrencyInputFormatter.format(amt),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: 'CASH',
                      icon: Icon(Icons.payments_outlined, size: 16),
                      label: Text('Tiền mặt'),
                    ),
                    ButtonSegment(
                      value: 'BANK',
                      icon: Icon(Icons.account_balance_outlined, size: 16),
                      label: Text('Chuyển khoản'),
                    ),
                  ],
                  selected: {_method},
                  onSelectionChanged: (v) => setState(() => _method = v.first),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú phiếu chi',
                    hintText: 'VD: Trả đợt 1 tiền nhập hàng...',
                    prefixIcon: Icon(Icons.note_outlined),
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
          onPressed: _isSaving ? null : _submit,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded, size: 18),
          label: Text(_isSaving ? 'Đang lưu…' : 'Xác nhận trả nợ'),
        ),
      ],
    );
  }
}
