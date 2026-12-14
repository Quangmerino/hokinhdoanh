import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/quick_amount_chips.dart';

Future<void> showAddDebtDialog(
  BuildContext context,
  BusinessController ctrl,
  HouseholdModel hh,
) async {
  final formKey = GlobalKey<FormState>();
  final amountCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  String actorName = hh.members.firstOrNull ?? hh.headName;
  bool isSaving = false;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.note_add_outlined, color: Colors.deepOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ghi nợ thêm: ${hh.name}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dư nợ hiện tại: ${AppFormatters.formatVnd(hh.currentDebt)}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: amountCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  validator: Validators.positiveCurrency,
                  decoration: const InputDecoration(
                    labelText: 'Số tiền ghi nợ thêm *',
                    prefixIcon: Icon(Icons.payments_outlined, size: 18),
                    suffixText: 'VNĐ',
                  ),
                ),
                const SizedBox(height: 8),
                QuickAmountChips(
                  amounts: const [50000, 100000, 200000, 500000],
                  onSelectAmount: (amt) => setDialogState(
                    () => amountCtrl.text = CurrencyInputFormatter.format(amt),
                  ),
                ),
                const SizedBox(height: 12),
                if (hh.members.length > 1) ...[
                  DropdownButtonFormField<String>(
                    initialValue: hh.members.contains(actorName) ? actorName : hh.members.first,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Người mua / nhận nợ',
                      prefixIcon: Icon(Icons.person_outline, size: 18),
                    ),
                    items: hh.members
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => actorName = v);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: descCtrl,
                  validator: (v) => Validators.required(v, 'Vui lòng nhập nội dung ghi nợ'),
                  decoration: const InputDecoration(
                    labelText: 'Nội dung / Lý do *',
                    hintText: 'VD: Mượn tiền mặt, nợ cũ chuyển sang...',
                    prefixIcon: Icon(Icons.edit_note_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: isSaving ? null : () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.deepOrange),
            onPressed: isSaving
                ? null
                : () async {
                    if (!formKey.currentState!.validate()) return;
                    setDialogState(() => isSaving = true);
                    final amount = AppFormatters.parseVnd(amountCtrl.text);
                    final err = await ctrl.addHouseholdDebt(
                      householdId: hh.id,
                      amount: amount,
                      description: descCtrl.text.trim(),
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            err ?? 'Đã ghi nợ thêm ${AppFormatters.formatVnd(amount)} cho ${hh.name}',
                          ),
                          backgroundColor: err != null ? Colors.red.shade700 : Colors.teal.shade700,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
            child: Text(isSaving ? 'Đang lưu…' : 'Lưu ghi nợ'),
          ),
        ],
      ),
    ),
  );

  amountCtrl.dispose();
  descCtrl.dispose();
}
