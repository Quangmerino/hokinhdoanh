import 'package:flutter/material.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';

void showNotificationsSheet(
  BuildContext context,
  BusinessController ctrl, {
  required VoidCallback onOpenInventoryAlerts,
  required VoidCallback onOpenMarketPrices,
  VoidCallback? onOpenMorningReport,
  Future<void> Function()? onSyncPending,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final semantic = context.appColors;
  final lowItems = ctrl.criticalLowStockProducts;
  final expiringItems = ctrl.expiringSoonProducts;
  final feed = ctrl.marketPriceFeed;
  final morning = ctrl.yesterdayMorningReport;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => ListenableBuilder(
      listenable: ctrl,
      builder: (ctx, _) => DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (ctx, scrollController) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: ListView(
          controller: scrollController,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '🔔 Trung Tâm Thông Báo',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () {
                    ctrl.markMarketAlertRead();
                    Navigator.pop(ctx);
                  },
                  child: const Text('Đóng'),
                ),
              ],
            ),
            const Divider(),

            // 0a. Thông báo bản ghi chưa đồng bộ (khi mất mạng)
            if (ctrl.pendingSyncCount > 0) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: semantic.warningBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: semantic.warning.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.cloud_off_rounded, color: semantic.warning, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Có ${ctrl.pendingSyncCount} bản ghi chưa đồng bộ lên máy chủ',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...List.generate(ctrl.pendingSyncQueue.length, (idx) {
                      final item = ctrl.pendingSyncQueue[idx];
                      return Row(
                        children: [
                          Expanded(
                            child: Text(
                              '• ${item['summary'] ?? 'Giao dịch chờ đồng bộ'}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Bỏ bản ghi lỗi này',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                            onPressed: () {
                              final id = item['id']?.toString() ?? '';
                              if (id.isNotEmpty) ctrl.discardPendingItem(id);
                            },
                          ),
                        ],
                      );
                    }),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 40),
                      ),
                      onPressed: ctrl.isSyncingPending
                          ? null
                          : () async {
                              Navigator.pop(ctx);
                              if (onSyncPending != null) {
                                await onSyncPending();
                              }
                            },
                      icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                      label: Text(
                        ctrl.isSyncingPending
                            ? 'Đang đồng bộ…'
                            : 'Đồng bộ ngay lên máy chủ',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // 0b. Báo cáo tổng kết 6h sáng ngày hôm trước
            if (ctrl.isMorningReportReady && onOpenMorningReport != null) ...[
              const Text(
                '☀️ Báo Cáo Tổng Kết 6h Sáng (Ngày Hôm Trước)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () {
                  Navigator.pop(ctx);
                  onOpenMorningReport();
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: semantic.infoBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: semantic.info.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.analytics_rounded, color: semantic.info),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tổng kết ngày ${morning.displayDate}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Doanh thu: ${AppFormatters.formatVnd(morning.totalRevenue)}'
                              '${ctrl.isOwner ? " • Lãi ròng: ${AppFormatters.formatVnd(morning.netProfit)}" : ""}'
                              ' • Nợ mới: ${AppFormatters.formatVnd(morning.newDebtAmount)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Bấm để xem đầy đủ tại tab Dòng tiền →',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: semantic.info,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 1. Bản tin Giá Thị Trường hàng ngày theo khu vực
            const Text(
              '📈 Bản Tin Giá Thị Trường Hôm Nay',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () {
                ctrl.markMarketAlertRead();
                Navigator.pop(ctx);
                onOpenMarketPrices();
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.teal.shade900.withValues(alpha: 0.35) : const Color(0xFFE0F2F1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.teal.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_outlined, color: Color(0xFF0F766E)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Khu vực ${ctrl.userProvince} (${LocationService.regionDisplayName(ctrl.userRegion)})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            feed?.summaryHeadline ??
                                'Bấm để xem bảng giá thị trường hàng ngày từ nguồn Bộ Công Thương & Sở Công Thương địa phương.',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Cảnh báo tồn kho < 10
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '⚠️ Cảnh Báo Tồn Kho Dưới 10 (${lowItems.length} mặt hàng)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                if (lowItems.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      onOpenInventoryAlerts();
                    },
                    child: const Text('Mở Kho Hàng'),
                  ),
              ],
            ),
            if (lowItems.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.green.shade900.withValues(alpha: 0.2) : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '✅ Tuyệt vời! Tất cả mặt hàng trong kho đều có số lượng từ 10 trở lên.',
                  style: TextStyle(fontSize: 12),
                ),
              )
            else
              ...lowItems.map((p) {
                final isOut = p.stockQty <= 0;
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: isOut ? Colors.red.shade100 : Colors.orange.shade100,
                    child: Icon(
                      isOut ? Icons.error_outline : Icons.warning_amber_rounded,
                      size: 18,
                      color: isOut ? Colors.red.shade700 : Colors.orange.shade800,
                    ),
                  ),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text(
                    isOut ? 'Đã hết hàng trong kho!' : 'Chỉ còn ${p.formattedStock} — cần nhập thêm',
                    style: TextStyle(fontSize: 11, color: isOut ? Colors.red : Colors.orange.shade800),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () {
                    Navigator.pop(ctx);
                    onOpenInventoryAlerts();
                  },
                );
              }),

            // 3. Cảnh báo Hạn Sử Dụng (HSD <= 30 ngày)
            if (expiringItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                '⏰ Cảnh Báo Hạn Sử Dụng / Sắp Hết Date (${expiringItems.length} mặt hàng)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              ...expiringItems.map((p) {
                final expired = p.isExpired;
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: expired ? Colors.red.shade100 : Colors.amber.shade100,
                    child: Icon(
                      Icons.event_busy,
                      size: 18,
                      color: expired ? Colors.red.shade700 : Colors.orange.shade800,
                    ),
                  ),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text(
                    expired
                        ? 'Đã quá hạn (${p.expiryDate}) — kiểm tra loại bỏ!'
                        : 'Còn ${p.daysUntilExpiry} ngày đến HSD (${p.expiryDate})',
                    style: TextStyle(fontSize: 11, color: expired ? Colors.red : Colors.orange.shade800),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () {
                    Navigator.pop(ctx);
                    onOpenInventoryAlerts();
                  },
                );
              }),
            ],
          ],
        ),
      ),
    ),
    ),
  );
}
