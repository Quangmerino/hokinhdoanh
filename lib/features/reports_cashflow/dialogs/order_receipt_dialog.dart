import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/qr_downloader.dart';
import '../../../core/utils/vietqr_helper.dart';
import '../../../core/widgets/modern_ui.dart';

Future<void> showOrderReceiptDialog(
  BuildContext context,
  BusinessController ctrl,
  OrderRecordModel order,
) async {
  final store = ctrl.storeConfig;
  final isSale = order.isSale;
  final cleanAcc = VietQrHelper.cleanAccountNumber(store.bankAccount);
  final showQr = isSale && order.debtAmount > 0 && cleanAcc.isNotEmpty;
  final payableAmount = order.debtAmount;
  final addInfo = 'Thanh toan don ${order.id}';

  final qr = showQr
      ? VietQrHelper.forStore(
          bankName: store.bankName,
          bankAccount: store.bankAccount,
          bankHolder: store.bankHolder,
          amount: payableAmount,
          addInfo: addInfo,
        )
      : null;
  final qrPayload = qr?.payload;
  final qrUrl = qr?.linkUrl;

  final itemLines = order.items.map(
    (it) =>
        '  - ${it.productName} x${it.quantity % 1 == 0 ? it.quantity.toInt() : it.quantity} = ${AppFormatters.formatVnd(it.lineTotal)}',
  );

  final receiptText = [
    '🧾 [${store.storeName}]',
    '${isSale ? "HÓA ĐƠN BÁN HÀNG" : "PHIẾU NHẬP KHO"} #${order.id}',
    'Thời gian: ${order.dateStr}',
    '--------------------------------',
    if (itemLines.isNotEmpty) ...itemLines else 'Chi tiết: ${order.description}',
    '--------------------------------',
    'Tổng tiền: ${AppFormatters.formatVnd(order.totalAmount)}',
    'Đã thanh toán: ${AppFormatters.formatVnd(order.paidAmount)}',
    if (order.debtAmount > 0) 'Còn ghi nợ: ${AppFormatters.formatVnd(order.debtAmount)}',
    if (showQr)
      'CK: ${store.bankName} - $cleanAcc${store.bankHolder.trim().isNotEmpty ? " (${store.bankHolder.trim().toUpperCase()})" : ""}',
    if (qrUrl != null) 'Link VietQR: $qrUrl',
    'Cảm ơn quý khách!',
  ].join('\n');

  await showDialog(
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
          if (ctrl.isOwner && order.canCancel)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: semantic.danger),
              onPressed: () async {
                final ok = await confirmDanger(
                  ctx,
                  title: 'Xác nhận hủy / hoàn đơn?',
                  message:
                      'Bạn có chắc muốn hủy đơn #${order.id} (${AppFormatters.formatVnd(order.totalAmount)})? '
                      'Tồn kho, công nợ và tiền đã thanh toán sẽ được hoàn trả tự động.',
                  confirmLabel: 'Hủy đơn',
                  cancelLabel: 'Không',
                );
                if (!ok) return;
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
