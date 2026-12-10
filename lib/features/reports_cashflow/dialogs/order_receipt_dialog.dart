import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';

String? _bankCodeForReceipt(String bankName) {
  final lower = bankName.toLowerCase().trim();
  if (lower.contains('mb')) return 'MB';
  if (lower.contains('vietcombank') || lower == 'vcb') return 'VCB';
  if (lower.contains('techcombank') || lower == 'tcb') return 'TCB';
  if (lower.contains('bidv')) return 'BIDV';
  if (lower.contains('vietinbank') || lower == 'icb') return 'ICB';
  if (lower.contains('acb')) return 'ACB';
  if (lower.contains('vpbank') || lower == 'vpb') return 'VPB';
  if (lower.contains('tpbank') || lower == 'tpb') return 'TPB';
  if (lower.contains('agribank') || lower == 'vba') return 'VBA';
  if (lower.contains('vib')) return 'VIB';
  if (lower.contains('sacombank') || lower == 'stb') return 'STB';
  if (lower.contains('hdbank') || lower == 'hdb') return 'HDB';
  return null;
}

void showOrderReceiptDialog(
  BuildContext context,
  BusinessController ctrl,
  OrderRecordModel order,
) {
  final store = ctrl.storeConfig;
  final isSale = order.orderType == 'SALE';
  final bankCode = _bankCodeForReceipt(store.bankName);
  String? qrUrl;
  if (isSale && store.bankAccount.trim().isNotEmpty && bankCode != null) {
    final cleanAcc = store.bankAccount.trim().replaceAll(' ', '');
    qrUrl = Uri.https(
      'img.vietqr.io',
      '/image/$bankCode-$cleanAcc-compact2.png',
      {
        'amount': (order.debtAmount > 0 ? order.debtAmount : order.totalAmount).toString(),
        'addInfo': 'Thanh toan don #${order.id}',
        if (store.bankHolder.trim().isNotEmpty) 'accountName': store.bankHolder.trim(),
      },
    ).toString();
  }

  final receiptText = [
    '🧾 [${store.storeName}]',
    '${isSale ? "HÓA ĐƠN BÁN HÀNG" : "PHIẾU NHẬP KHO"} #${order.id}',
    'Thời gian: ${order.dateStr}',
    '--------------------------------',
    'Chi tiết: ${order.description}',
    'Tổng tiền: ${AppFormatters.formatVnd(order.totalAmount)}',
    'Đã thanh toán: ${AppFormatters.formatVnd(order.paidAmount)}',
    if (order.debtAmount > 0) 'Còn ghi nợ: ${AppFormatters.formatVnd(order.debtAmount)}',
    if (isSale && store.bankAccount.trim().isNotEmpty)
      'CK: ${store.bankName} - ${store.bankAccount} (${store.bankHolder})',
    if (qrUrl != null) 'Link VietQR: $qrUrl',
    'Cảm ơn quý khách!',
  ].join('\n');

  showDialog(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              isSale ? Icons.receipt_long : Icons.move_to_inbox,
              color: isSale ? const Color(0xFF0F766E) : Colors.indigo,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${isSale ? "Hóa Đơn Bán" : "Phiếu Nhập"} #${order.id}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SelectableText(receiptText, style: const TextStyle(fontSize: 12, height: 1.45)),
                ),
                if (qrUrl != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Image.network(
                      qrUrl,
                      height: 200,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (ctrl.isOwner)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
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
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Không')),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Colors.red),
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
                      content: Text(err ?? 'Đã hủy & hoàn trả đơn hàng #${order.id}!'),
                      backgroundColor: err != null ? Colors.red.shade700 : Colors.teal.shade700,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.undo, size: 16),
              label: const Text('Hủy / Hoàn đơn'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: receiptText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Đã sao chép hóa đơn & link VietQR gửi Zalo!'),
                  backgroundColor: Color(0xFF0F766E),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Gửi Zalo'),
          ),
        ],
      );
    },
  );
}
