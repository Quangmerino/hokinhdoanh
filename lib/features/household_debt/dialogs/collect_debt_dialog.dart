import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/quick_amount_chips.dart';

void showCollectDebtDialog(BuildContext context, BusinessController ctrl, HouseholdModel hh) {
  showDialog(
    context: context,
    builder: (_) => _CollectDebtDialog(ctrl: ctrl, hh: hh),
  );
}

class _CollectDebtDialog extends StatefulWidget {
  final BusinessController ctrl;
  final HouseholdModel hh;

  const _CollectDebtDialog({required this.ctrl, required this.hh});

  @override
  State<_CollectDebtDialog> createState() => _CollectDebtDialogState();
}

class _CollectDebtDialogState extends State<_CollectDebtDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _shellCtrl;
  late final TextEditingController _noteCtrl;
  String _method = 'CASH';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: widget.hh.currentDebt > 0 ? CurrencyInputFormatter.format(widget.hh.currentDebt) : '0',
    );
    _shellCtrl = TextEditingController(
      text: (widget.hh.currentDebt == 0 && widget.hh.containerOwed > 0)
          ? widget.hh.containerOwed.toString()
          : '0',
    );
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _shellCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final amt = AppFormatters.parseVnd(_amountCtrl.text);
    final shells = int.tryParse(_shellCtrl.text.trim()) ?? 0;

    if (amt <= 0 && shells <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập số tiền thu (> 0đ) hoặc số vỏ hoàn trả (> 0 vỏ)!'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (widget.hh.currentDebt > 0 && amt > widget.hh.currentDebt) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Số tiền thu (${AppFormatters.formatVnd(amt)}) không được vượt quá dư nợ hiện tại (${AppFormatters.formatVnd(widget.hh.currentDebt)})!',
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final err = await widget.ctrl.collectHouseholdDebt(
      householdId: widget.hh.id,
      amount: amt,
      containersReturned: shells,
      method: _method,
      note: _noteCtrl.text.trim(),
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
        content: Text(
          'Đã ghi nhận: ${amt > 0 ? "Thu ${AppFormatters.formatVnd(amt)}" : ""}'
          '${amt > 0 && shells > 0 ? " & " : ""}'
          '${shells > 0 ? "Trả $shells vỏ" : ""} từ ${widget.hh.name}',
        ),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hh = widget.hh;
    final payingAmount = AppFormatters.parseVnd(_amountCtrl.text);
    final remainingDebt = max(0, hh.currentDebt - payingAmount);
    final payingShell = int.tryParse(_shellCtrl.text.trim()) ?? 0;
    final remainingShell = max(0, hh.containerOwed - payingShell);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: isDark ? Colors.green.shade900 : Colors.green.shade100,
            child: Icon(Icons.payments_outlined, color: isDark ? Colors.greenAccent : Colors.green.shade700),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Thu Nợ & Trả Vỏ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(
                  hh.name,
                  style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.grey.shade700),
                  overflow: TextOverflow.ellipsis,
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
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.amber.shade900.withValues(alpha: 0.25) : Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDark ? Colors.amber.shade700 : Colors.amber.shade300),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tổng dư nợ hiện tại:', style: TextStyle(fontSize: 12)),
                          Text(
                            AppFormatters.formatVnd(hh.currentDebt),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.orangeAccent : Colors.deepOrange,
                            ),
                          ),
                        ],
                      ),
                      if (hh.containerOwed > 0) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Số vỏ bình/két đang giữ:', style: TextStyle(fontSize: 12)),
                            Text(
                              '${hh.containerOwed} vỏ',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.lightBlueAccent : Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                      ],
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
                  decoration: InputDecoration(
                    labelText: 'Số tiền khách trả',
                    prefixIcon: const Icon(Icons.attach_money),
                    suffixText: 'VNĐ',
                    suffixStyle: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.greenAccent : Colors.green.shade800,
                    ),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    helperText: 'Nhập 0đ nếu khách chỉ hoàn trả vỏ bình/két',
                  ),
                  validator: (v) => Validators.nonNegativeCurrency(v, 'Số tiền không được âm'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),

                if (hh.currentDebt > 0) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Trả hết 100%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        backgroundColor: isDark ? Colors.green.shade900 : Colors.green.shade100,
                        onPressed: () => setState(() => _amountCtrl.text = CurrencyInputFormatter.format(hh.currentDebt)),
                      ),
                      if (hh.currentDebt >= 100000)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text('Trả 50%', style: TextStyle(fontSize: 11)),
                          onPressed: () => setState(
                            () => _amountCtrl.text = CurrencyInputFormatter.format((hh.currentDebt / 2).round()),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  QuickAmountChips(
                    amounts: const [100000, 200000, 500000, 1000000],
                    onSelectAmount: (amt) => setState(
                      () => _amountCtrl.text = CurrencyInputFormatter.format(min(amt, hh.currentDebt)),
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                if (hh.containerOwed > 0) ...[
                  TextFormField(
                    controller: _shellCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Số vỏ két/bình khách hoàn trả',
                      prefixIcon: const Icon(Icons.recycling_outlined),
                      suffixIcon: TextButton(
                        onPressed: () => setState(() => _shellCtrl.text = hh.containerOwed.toString()),
                        child: const Text('Trả hết vỏ', style: TextStyle(fontSize: 11)),
                      ),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                    validator: (v) => Validators.nonNegativeNumber(v, 'Số vỏ không hợp lệ'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                ],

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.teal.shade900.withValues(alpha: 0.3) : Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Dư nợ còn lại sau thu:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      Text(
                        '${AppFormatters.formatVnd(remainingDebt)}${hh.containerOwed > 0 ? " • $remainingShell vỏ" : ""}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.tealAccent : Colors.teal.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'CASH', icon: Icon(Icons.payments_outlined, size: 16), label: Text('Tiền mặt')),
                    ButtonSegment(value: 'BANK', icon: Icon(Icons.qr_code, size: 16), label: Text('Chuyển khoản')),
                  ],
                  selected: {_method},
                  onSelectionChanged: (v) => setState(() => _method = v.first),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú (tùy chọn)',
                    hintText: 'VD: Trả nợ tiền bia đợt 1...',
                    prefixIcon: Icon(Icons.edit_note_outlined),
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
          label: Text(_isSaving ? 'Đang lưu...' : 'Xác Nhận'),
        ),
      ],
    );
  }
}
