import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';

Future<void> showCloseDrawerDialog(
  BuildContext context,
  BusinessController ctrl,
) async {
  final formKey = GlobalKey<FormState>();
  final countedCtrl = TextEditingController(
    text: CurrencyInputFormatter.format(ctrl.totalCashBalance > 0 ? ctrl.totalCashBalance : 0),
  );
  final noteCtrl = TextEditingController();
  bool isSaving = false;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final counted = AppFormatters.parseVnd(countedCtrl.text);
        final diff = counted - ctrl.totalCashBalance;
        final semantic = ctx.appColors;

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.point_of_sale_rounded, color: Color(0xFF0F766E)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Chốt Két Cuối Ca',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (ctrl.isOwner) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: semantic.subtleSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: semantic.cardBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Tiền mặt theo sổ sách:',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              AppFormatters.formatVnd(ctrl.totalCashBalance),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: countedCtrl,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        CurrencyInputFormatter(),
                      ],
                      validator: (v) =>
                          Validators.nonNegativeCurrency(v, 'Số tiền kiểm đếm không hợp lệ'),
                      decoration: const InputDecoration(
                        labelText: 'Tiền mặt thực đếm trong két *',
                        prefixIcon: Icon(Icons.payments_outlined),
                        suffixText: 'VNĐ',
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    if (ctrl.isOwner) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: diff == 0
                              ? semantic.successBg
                              : (diff > 0 ? semantic.infoBg : semantic.warningBg),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          diff == 0
                              ? '✅ Khớp sổ sách (chênh lệch 0đ)'
                              : diff > 0
                                  ? '⬆️ Thừa két ${AppFormatters.formatVnd(diff)} (sẽ ghi phiếu điều chỉnh thu)'
                                  : '⬇️ Thiếu két ${AppFormatters.formatVnd(diff.abs())} (sẽ ghi phiếu điều chỉnh chi)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: diff == 0
                                ? semantic.success
                                : (diff > 0 ? semantic.info : semantic.warning),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú bàn giao ca (tùy chọn)',
                        hintText: 'VD: Ca sáng bàn giao đủ tiền lẻ...',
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
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => isSaving = true);
                      final countedCash = AppFormatters.parseVnd(countedCtrl.text);
                      final res = await ctrl.closeCashDrawer(
                        countedCash: countedCash,
                        note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (context.mounted) {
                        final msg = res.error ??
                            (res.result != null
                                ? (res.result!.difference == 0
                                    ? 'Chốt két thành công! Tiền mặt khớp sổ sách.'
                                    : 'Chốt két thành công! Đã ghi nhận chênh lệch ${res.result!.difference > 0 ? "+" : ""}${AppFormatters.formatVnd(res.result!.difference)}.')
                                : 'Chốt két thành công!');
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(msg),
                            backgroundColor: res.error != null
                                ? Colors.red.shade700
                                : Colors.teal.shade700,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
              icon: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_rounded, size: 18),
              label: Text(isSaving ? 'Đang chốt…' : 'Xác nhận chốt két'),
            ),
          ],
        );
      },
    ),
  );

  countedCtrl.dispose();
  noteCtrl.dispose();
}
