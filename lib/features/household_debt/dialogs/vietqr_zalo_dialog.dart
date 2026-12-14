import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/vietqr_helper.dart';

void showVietQrZaloDialog(
  BuildContext context,
  BusinessController ctrl,
  HouseholdModel hh,
) {
  final store = ctrl.storeConfig;
  final cleanAcc = VietQrHelper.cleanAccountNumber(store.bankAccount);
  final hasBankAcc = cleanAcc.isNotEmpty;
  final addInfo = 'Thanh toan cong no ${hh.name}';

  final qrPayload = hasBankAcc
      ? VietQrHelper.buildEmvCoPayload(
          bankName: store.bankName,
          accountNumber: cleanAcc,
          amount: hh.currentDebt > 0 ? hh.currentDebt : 0,
          addInfo: addInfo,
        )
      : null;

  final qrLinkUrl = hasBankAcc
      ? VietQrHelper.buildQuickLinkUrl(
          bankName: store.bankName,
          accountNumber: cleanAcc,
          amount: hh.currentDebt > 0 ? hh.currentDebt : 0,
          addInfo: addInfo,
          accountName: store.bankHolder,
        )
      : null;

  final reminderLines = <String>[
    '[${store.storeName} - PHIẾU ĐỐI CHIẾU CÔNG NỢ]',
    'Kính gửi: ${hh.name}',
    '- Tổng dư nợ hiện tại: ${AppFormatters.formatVnd(hh.currentDebt)}',
    if (hh.containerOwed > 0) '- Vỏ/Bao bì đang giữ: ${hh.containerOwed} vỏ',
    if (hasBankAcc)
      'Thanh toán CK: ${store.bankName} - STK: $cleanAcc${store.bankHolder.trim().isNotEmpty ? " (${store.bankHolder.trim().toUpperCase()})" : ""}.'
    else
      '(Chưa cấu hình STK ngân hàng trong Cài đặt cửa hàng)',
    if (qrLinkUrl != null) 'Link mã QR thanh toán nhanh: $qrLinkUrl',
    'Xin cảm ơn quý khách!',
  ];
  final reminderText = reminderLines.join('\n');

  showDialog(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final colors = theme.colorScheme;
      final semantic = ctx.appColors;

      return AlertDialog(
        title: const Text('Phiếu nhắc nợ & VietQR'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!hasBankAcc)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: semantic.warningBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: semantic.warning.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      'Chưa cấu hình Số tài khoản ngân hàng. Hãy vào Cài đặt cửa hàng để nhập STK tạo mã VietQR tự động.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  )
                else if (qrPayload != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: VietQrCard(
                      payload: qrPayload,
                      bankName: store.bankName,
                      accountNumber: cleanAcc,
                      accountHolder: store.bankHolder,
                      amount: hh.currentDebt > 0 ? hh.currentDebt : 0,
                      addInfo: addInfo,
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: semantic.dangerBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: semantic.danger.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      'Ngân hàng "${store.bankName}" chưa khớp mã BIN VietQR. Hãy chọn lại ngân hàng trong Cài đặt cửa hàng.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: semantic.subtleSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: semantic.cardBorder),
                  ),
                  child: SelectableText(
                    reminderText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (hh.phone.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Zalo khách hàng: https://zalo.me/${hh.phone.trim().replaceAll(RegExp(r'[^0-9]'), '')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: reminderText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Đã sao chép phiếu nhắc nợ & link VietQR để dán gửi Zalo!',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('Sao chép gửi Zalo'),
          ),
        ],
      );
    },
  );
}
