import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/qr_downloader.dart';
import '../../../core/utils/vietqr_helper.dart';

void showOrderReceiptDialog(
  BuildContext context,
  BusinessController ctrl,
  OrderRecordModel order,
) {
  final store = ctrl.storeConfig;
  final isSale = order.orderType == 'SALE';
  final cleanAcc = VietQrHelper.cleanAccountNumber(store.bankAccount);
  final payableAmount = order.debtAmount > 0 ? order.debtAmount : order.totalAmount;
  final addInfo = 'Thanh toan don ${order.id}';

  final qrPayload = (isSale && cleanAcc.isNotEmpty)
      ? VietQrHelper.buildEmvCoPayload(
          bankName: store.bankName,
          accountNumber: cleanAcc,
          amount: payableAmount,
          addInfo: addInfo,
        )
      : null;

  final qrUrl = (isSale && cleanAcc.isNotEmpty)
      ? VietQrHelper.buildQuickLinkUrl(
          bankName: store.bankName,
          accountNumber: cleanAcc,
          amount: payableAmount,
          addInfo: addInfo,
          accountName: store.bankHolder,
        )
      : null;

  final receiptText = [
    '🧾 [${store.storeName}]',
    '${isSale ? "HÓA ĐƠN BÁN HÀNG" : "PHIẾU NHẬP KHO"} #${order.id}',
    'Thời gian: ${order.dateStr}',
    '--------------------------------',
    'Chi tiết: ${order.description}',
    'Tổng tiền: ${AppFormatters.formatVnd(order.totalAmount)}',
    'Đã thanh toán: ${AppFormatters.formatVnd(order.paidAmount)}',
    if (order.debtAmount > 0) 'Còn ghi nợ: ${AppFormatters.formatVnd(order.debtAmount)}',
    if (isSale && cleanAcc.isNotEmpty)
      'CK: ${store.bankName} - $cleanAcc${store.bankHolder.trim().isNotEmpty ? " (${store.bankHolder.trim().toUpperCase()})" : ""}',
    if (qrUrl != null) 'Link VietQR: $qrUrl',
    'Cảm ơn quý khách!',
  ].join('\n');

  showDialog(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final colors = theme.colorScheme;
      final semantic = ctx.appColors;

      return AlertDialog(
        title: Row(
          children: [
            Icon(
              isSale ? Icons.receipt_long_rounded : Icons.move_to_inbox_rounded,
              color: isSale ? colors.primary : colors.secondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${isSale ? "Hóa đơn bán" : "Phiếu nhập"} #${order.id}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (qrPayload != null) ...[
                  VietQrCard(
                    payload: qrPayload,
                    bankName: store.bankName,
                    accountNumber: cleanAcc,
                    accountHolder: store.bankHolder,
                    amount: payableAmount,
                    addInfo: addInfo,
                    qrSize: 185,
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: semantic.subtleSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: semantic.cardBorder),
                  ),
                  child: SelectableText(
                    receiptText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurface,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (ctrl.isOwner)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: semantic.danger),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: ctx,
                  builder: (c) => AlertDialog(
                    title: const Text('Xác nhận hủy / hoàn đơn?'),
                    content: Text(
                      'Bạn có chắc muốn hủy đơn #${order.id} (${AppFormatters.formatVnd(order.totalAmount)})? '
                      'Tiền đã thanh toán sẽ được ghi hoàn lại vào Sổ quỹ.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Không'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: semantic.danger,
                        ),
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Hủy đơn'),
                      ),
                    ],
                  ),
                );
                if (ok != true) return;
                final err = await ctrl.cancelOrder(order.id);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        err ?? 'Đã hủy & hoàn trả đơn hàng #${order.id}!',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.undo_rounded, size: 17),
              label: const Text('Hủy / Hoàn đơn'),
            ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: () async {
              final msg = await QrAndReceiptExporter.printThermalReceipt(
                title: 'Hoa don #${order.id}',
                bodyText: receiptText,
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(msg)),
              );
            },
            icon: const Icon(Icons.print_rounded, size: 17),
            label: const Text('In 58mm'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: receiptText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Đã sao chép hóa đơn & link VietQR gửi Zalo!'),
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('Gửi Zalo'),
          ),
        ],
      );
    },
  );
}
