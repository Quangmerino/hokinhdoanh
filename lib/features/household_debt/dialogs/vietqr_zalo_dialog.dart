import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';

String? _resolveVietQrBankCode(String bankName) {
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

void showVietQrZaloDialog(BuildContext context, BusinessController ctrl, HouseholdModel hh) {
  final store = ctrl.storeConfig;
  final hasBankAcc = store.bankAccount.trim().isNotEmpty;
  final bankCode = _resolveVietQrBankCode(store.bankName);
  final addInfo = 'Thanh toan cong no ${hh.name}';

  String? qrImageUrl;
  if (hasBankAcc && bankCode != null) {
    final cleanAcc = store.bankAccount.trim().replaceAll(' ', '');
    final params = <String, String>{
      if (hh.currentDebt > 0) 'amount': hh.currentDebt.toString(),
      'addInfo': addInfo,
      if (store.bankHolder.trim().isNotEmpty) 'accountName': store.bankHolder.trim(),
    };
    qrImageUrl = Uri.https(
      'img.vietqr.io',
      '/image/$bankCode-$cleanAcc-compact2.png',
      params,
    ).toString();
  }

  final reminderLines = <String>[
    '[${store.storeName} - PHIẾU ĐỐI CHIẾU CÔNG NỢ]',
    'Kính gửi: ${hh.name}',
    '- Tổng dư nợ hiện tại: ${AppFormatters.formatVnd(hh.currentDebt)}',
    if (hh.containerOwed > 0) '- Vỏ/Bao bì đang giữ: ${hh.containerOwed} vỏ',
    if (hasBankAcc)
      'Thanh toán CK: ${store.bankName} - STK: ${store.bankAccount} (${store.bankHolder}).'
    else
      '(Chưa cấu hình STK ngân hàng trong Cài đặt cửa hàng)',
    if (qrImageUrl != null) 'Link mã QR thanh toán nhanh: $qrImageUrl',
    'Xin cảm ơn quý khách!',
  ];
  final reminderText = reminderLines.join('\n');

  showDialog(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('📲 Phiếu Nhắc Nợ & VietQR Zalo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!hasBankAcc)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.orange.shade900.withValues(alpha: 0.3) : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.orange.shade400),
                    ),
                    child: const Text(
                      '⚠️ Chưa cấu hình Số tài khoản ngân hàng. Hãy vào Cài đặt cửa hàng (⚙️ trên thanh tiêu đề) để nhập STK tạo mã VietQR tự động.',
                      style: TextStyle(fontSize: 12),
                    ),
                  )
                else if (qrImageUrl != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Image.network(
                      qrImageUrl,
                      height: 240,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const SizedBox(
                          height: 180,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Không thể tải ảnh VietQR lúc này. Bạn vẫn có thể sao chép nội dung bên dưới để gửi Zalo.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(reminderText, style: const TextStyle(fontSize: 12)),
                ),
                if (hh.phone.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Zalo khách hàng: https://zalo.me/${hh.phone.trim().replaceAll(RegExp(r'[^0-9]'), '')}',
                    style: TextStyle(fontSize: 11, color: isDark ? Colors.tealAccent : Colors.teal.shade800),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: reminderText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Đã sao chép phiếu nhắc nợ & link VietQR để dán gửi Zalo!'),
                  backgroundColor: Color(0xFF0F766E),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Sao chép gửi Zalo'),
          ),
        ],
      );
    },
  );
}
