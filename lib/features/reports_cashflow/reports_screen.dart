import 'package:flutter/material.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/csv_exporter.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/modern_ui.dart';
import 'dialogs/manual_cash_dialog.dart';
import 'dialogs/order_receipt_dialog.dart';

class ReportsCashflowScreen extends StatefulWidget {
  final BusinessController controller;

  const ReportsCashflowScreen({super.key, required this.controller});

  @override
  State<ReportsCashflowScreen> createState() => _ReportsCashflowScreenState();
}

class _ReportsCashflowScreenState extends State<ReportsCashflowScreen> {
  BusinessController get ctrl => widget.controller;

  DateTime _parseAnchorDate(String iso) {
    return DateTime.tryParse(iso) ?? DateTime.now();
  }

  String _toIsoDate(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  bool _matchesPeriod(String dateStr, String anchorIso, String gran) {
    if (dateStr.length < 10) return false;
    final prefix = dateStr.substring(0, 10);
    if (gran == 'DAY') return prefix == anchorIso;
    if (gran == 'MONTH') return prefix.startsWith(anchorIso.substring(0, 7));
    if (gran == 'YEAR') return prefix.startsWith(anchorIso.substring(0, 4));
    if (gran == 'WEEK') {
      final anchorDate = _parseAnchorDate(anchorIso);
      final monday = DateTime(anchorDate.year, anchorDate.month, anchorDate.day)
          .subtract(Duration(days: anchorDate.weekday - 1));
      final sunday = monday.add(const Duration(days: 6));
      final itemDate = DateTime.tryParse(prefix);
      if (itemDate == null) return false;
      return !itemDate.isBefore(monday) && !itemDate.isAfter(sunday);
    }
    return true;
  }

  String _formatPeriodLabel(String anchorIso, String gran) {
    final d = _parseAnchorDate(anchorIso);
    if (gran == 'DAY') {
      return 'Ngày ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    }
    if (gran == 'WEEK') {
      final monday = DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));
      final sunday = monday.add(const Duration(days: 6));
      return 'Tuần ${monday.day.toString().padLeft(2, '0')}/${monday.month.toString().padLeft(2, '0')} – ${sunday.day.toString().padLeft(2, '0')}/${sunday.month.toString().padLeft(2, '0')}/${sunday.year}';
    }
    if (gran == 'MONTH') {
      return 'Tháng ${d.month.toString().padLeft(2, '0')}/${d.year}';
    }
    return 'Năm ${d.year}';
  }

  void _shiftPeriod(int delta) {
    final d = _parseAnchorDate(ctrl.reportAnchorDate);
    DateTime next;
    switch (ctrl.reportGranularity) {
      case 'DAY':
        next = d.add(Duration(days: delta));
        break;
      case 'WEEK':
        next = d.add(Duration(days: delta * 7));
        break;
      case 'MONTH':
        next = DateTime(d.year, d.month + delta, 1);
        break;
      case 'YEAR':
      default:
        next = DateTime(d.year + delta, d.month, 1);
        break;
    }
    ctrl.setReportAnchorDate(_toIsoDate(next));
  }

  Future<void> _pickAnchorDate() async {
    final initial = _parseAnchorDate(ctrl.reportAnchorDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      ctrl.setReportAnchorDate(_toIsoDate(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final anchor = ctrl.reportAnchorDate;
    final gran = ctrl.reportGranularity;

    // Lọc đơn BÁN HÀNG, toàn bộ đơn hàng trong kỳ & giao dịch dòng tiền
    final filteredAllOrders = ctrl.orders
        .where((o) => _matchesPeriod(o.dateStr, anchor, gran))
        .toList();
    final filteredSaleOrders = filteredAllOrders
        .where((o) => o.orderType == 'SALE')
        .toList();

    final filteredCash = ctrl.cashTransactions
        .where((c) => _matchesPeriod(c.dateStr, anchor, gran))
        .toList();

    final totalRev = filteredSaleOrders.fold<int>(0, (s, o) => s + o.totalAmount);
    final totalCogs = filteredSaleOrders.fold<int>(0, (s, o) => s + o.cogs);
    final grossProfit = totalRev - totalCogs;
    final operatingExpense = filteredCash
        .where((c) => c.flow == 'OUT' && c.category == 'OPERATING_EXPENSE')
        .fold<int>(0, (s, c) => s + c.amount);
    final netProfit = grossProfit - operatingExpense;

    final cashIn = filteredCash.where((c) => c.flow == 'IN').fold<int>(0, (s, c) => s + c.amount);
    final cashOut = filteredCash.where((c) => c.flow == 'OUT').fold<int>(0, (s, c) => s + c.amount);
    final netCash = cashIn - cashOut;

    final roots = ctrl.categories.where((c) => c.parentId == null).toList();
    final rootIds = roots.map((r) => r.id).toSet();
    final otherCatRev = filteredSaleOrders
        .where((o) => !rootIds.contains(o.categoryRootId))
        .fold<int>(0, (s, o) => s + o.totalAmount);

    final semantic = context.appColors;
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final pagePad = AppLayout.pagePadding(width);
        final cardPad = AppLayout.cardPadding(width);
        final gap = AppLayout.gap(width);

        final ordersCard = Card(
          child: Padding(
            padding: cardPad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🧾 Lịch Sử Hóa Đơn Trong Kỳ (${filteredAllOrders.length} đơn)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const Divider(),
                if (filteredAllOrders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: ModernEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'Chưa có hóa đơn trong kỳ',
                      message: 'Các đơn bán hàng và phiếu nhập kho trong kỳ này sẽ hiển thị tại đây.',
                    ),
                  )
                else
                  ...filteredAllOrders.map((o) {
                    final isSale = o.orderType == 'SALE';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onTap: () => showOrderReceiptDialog(context, ctrl, o),
                      leading: CircleAvatar(
                        backgroundColor: isSale
                            ? (isDark ? Colors.teal.shade900 : Colors.teal.shade100)
                            : (isDark ? Colors.indigo.shade900 : Colors.indigo.shade100),
                        child: Icon(
                          isSale ? Icons.receipt_long : Icons.move_to_inbox,
                          size: 18,
                          color: isSale
                              ? (isDark ? Colors.tealAccent : Colors.teal.shade800)
                              : (isDark ? Colors.indigoAccent : Colors.indigo.shade800),
                        ),
                      ),
                      title: Text(
                        '${isSale ? "Đơn bán" : "Phiếu nhập"} #${o.id} • ${AppFormatters.formatVnd(o.totalAmount)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      subtitle: Text(
                        '${o.dateStr} • ${o.description}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            o.debtAmount > 0 ? 'Nợ: ${AppFormatters.formatCompact(o.debtAmount)}' : 'Đã thu đủ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: o.debtAmount > 0 ? Colors.deepOrange : Colors.green,
                            ),
                          ),
                          const Text('Xem / Zalo ›', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );

        final cashflowCard = Card(
          child: Padding(
            padding: cardPad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '📒 Sổ Quỹ Dòng Tiền Ra / Vào Chi Tiết (${filteredCash.length} phiếu)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const Divider(),
                if (filteredCash.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: ModernEmptyState(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Chưa có giao dịch thu chi',
                      message: 'Bấm "+ Thu/Chi" ở trên để ghi nhận các khoản chi phí hoặc thu nhập khác.',
                    ),
                  )
                else
                  ...filteredCash.map((tx) {
                    final isIn = tx.flow == 'IN';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: isIn
                            ? (isDark ? Colors.green.shade900 : Colors.green.shade100)
                            : (isDark ? Colors.red.shade900 : Colors.red.shade100),
                        child: Text(
                          isIn ? '+' : '-',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isIn
                                ? (isDark ? Colors.green.shade200 : Colors.green.shade800)
                                : (isDark ? Colors.red.shade200 : Colors.red.shade800),
                          ),
                        ),
                      ),
                      title: Text(tx.note, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text('${tx.dateStr} • ${tx.method == "BANK" ? "Chuyển khoản" : "Tiền mặt"}'),
                      trailing: Text(
                        '${isIn ? "+" : "-"}${AppFormatters.formatVnd(tx.amount)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isIn
                              ? (isDark ? Colors.green.shade300 : Colors.green.shade700)
                              : (isDark ? Colors.red.shade300 : Colors.red.shade700),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );

        final yesterdayReport = ctrl.yesterdayMorningReport;
        final todayDrawer = ctrl.todayCashDrawerSummary;

        return ListView(
          padding: pagePad,
          children: [
            // Báo cáo tổng kết ngày hôm trước (tự động sẵn sàng từ 6h sáng mỗi ngày)
            if (ctrl.isMorningReportReady) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: Container(
                  padding: cardPad,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? [const Color(0xFF0F2928), const Color(0xFF131C26)]
                          : [const Color(0xFFF0FDFA), Colors.white],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ModernSectionHeader(
                        icon: Icons.wb_sunny_rounded,
                        iconColor: semantic.warning,
                        title: 'Báo cáo 6h sáng · Ngày ${yesterdayReport.displayDate}',
                        subtitle:
                            'Tổng kết doanh thu, lợi nhuận & công nợ của ngày hôm trước',
                        trailing: Wrap(
                          spacing: 6,
                          children: [
                            if (ctrl.hasUnreadMorningReport)
                              ModernStatusBadge(
                                label: 'Mới',
                                color: semantic.warning,
                                backgroundColor: semantic.warningBg,
                              ),
                            TextButton(
                              onPressed: () => ctrl.openYesterdayMorningReport(),
                              child: const Text('Lọc ngày hôm qua'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ResponsiveKpiGrid(
                        maxColumns: 4,
                        minItemWidth: 155,
                        spacing: 10,
                        children: [
                          ModernKpiCard(
                            label: 'Doanh thu hôm qua',
                            value: AppFormatters.formatVnd(yesterdayReport.totalRevenue),
                            subtitle: '${yesterdayReport.saleOrderCount} đơn bán',
                            icon: Icons.point_of_sale_rounded,
                            accentColor: colors.primary,
                            accentBg: colors.primaryContainer.withValues(alpha: 0.7),
                          ),
                          ModernKpiCard(
                            label: 'Lãi gộp hôm qua',
                            value: ctrl.isOwner
                                ? AppFormatters.formatVnd(yesterdayReport.grossProfit)
                                : 'Ẩn',
                            subtitle: ctrl.isOwner
                                ? 'Vốn: ${AppFormatters.formatCompact(yesterdayReport.totalCogs)}'
                                : 'Chỉ Chủ hộ xem',
                            icon: Icons.savings_rounded,
                            accentColor: semantic.success,
                            accentBg: semantic.successBg,
                          ),
                          ModernKpiCard(
                            label: 'Lãi ròng hôm qua',
                            value: ctrl.isOwner
                                ? AppFormatters.formatVnd(yesterdayReport.netProfit)
                                : 'Ẩn',
                            subtitle: ctrl.isOwner
                                ? 'Chi phí: ${AppFormatters.formatCompact(yesterdayReport.operatingExpense)}'
                                : 'Chỉ Chủ hộ xem',
                            icon: Icons.auto_graph_rounded,
                            accentColor: yesterdayReport.netProfit >= 0
                                ? semantic.info
                                : semantic.danger,
                            accentBg: yesterdayReport.netProfit >= 0
                                ? semantic.infoBg
                                : semantic.dangerBg,
                          ),
                          ModernKpiCard(
                            label: 'Công nợ hôm qua',
                            value: AppFormatters.formatVnd(yesterdayReport.newDebtAmount),
                            subtitle:
                                'Thu nợ: ${AppFormatters.formatCompact(yesterdayReport.debtCollectedAmount)} · Tổng nợ: ${AppFormatters.formatCompact(yesterdayReport.totalCurrentHouseholdDebt)}',
                            icon: Icons.receipt_long_rounded,
                            accentColor: semantic.warning,
                            accentBg: semantic.warningBg,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: gap),
            ],

            // Thẻ Chốt két hôm nay (tách Tiền mặt vs Chuyển khoản vs Ghi nợ mới vs Thu nợ cũ)
            Card(
              child: Padding(
                padding: cardPad,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ModernSectionHeader(
                      icon: Icons.point_of_sale_rounded,
                      iconColor: colors.primary,
                      title: 'Chốt két hôm nay (${todayDrawer.displayDate})',
                      subtitle: 'Đối soát nhanh tiền mặt trong két & chuyển khoản cuối ngày',
                    ),
                    const SizedBox(height: 12),
                    ResponsiveKpiGrid(
                      maxColumns: 4,
                      minItemWidth: 155,
                      spacing: 10,
                      children: [
                        ModernKpiCard(
                          label: 'Tiền mặt thực thu',
                          value: AppFormatters.formatVnd(todayDrawer.cashIn),
                          subtitle: 'Chi mặt/quỹ: ${AppFormatters.formatCompact(todayDrawer.cashOut)}',
                          icon: Icons.payments_rounded,
                          accentColor: semantic.success,
                          accentBg: semantic.successBg,
                        ),
                        ModernKpiCard(
                          label: 'Chuyển khoản hôm nay',
                          value: AppFormatters.formatVnd(todayDrawer.bankIn),
                          subtitle: 'Đã về tài khoản NH',
                          icon: Icons.qr_code_rounded,
                          accentColor: semantic.info,
                          accentBg: semantic.infoBg,
                        ),
                        ModernKpiCard(
                          label: 'Ghi nợ mới hôm nay',
                          value: AppFormatters.formatVnd(todayDrawer.newDebtAmount),
                          subtitle: '${todayDrawer.saleOrderCount} đơn bán hôm nay',
                          icon: Icons.person_add_alt_1_rounded,
                          accentColor: semantic.warning,
                          accentBg: semantic.warningBg,
                        ),
                        ModernKpiCard(
                          label: 'Thu nợ cũ hôm nay',
                          value: AppFormatters.formatVnd(todayDrawer.debtCollectedAmount),
                          subtitle: 'Tổng nợ hiện còn: ${AppFormatters.formatCompact(todayDrawer.totalCurrentHouseholdDebt)}',
                          icon: Icons.check_circle_outline_rounded,
                          accentColor: colors.primary,
                          accentBg: colors.primaryContainer.withValues(alpha: 0.7),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: gap),

            // Granularity & Period Navigation Bar
            Card(
              child: Padding(
                padding: cardPad,
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'DAY', label: Text('Ngày')),
                        ButtonSegment(value: 'WEEK', label: Text('Tuần')),
                        ButtonSegment(value: 'MONTH', label: Text('Tháng')),
                        ButtonSegment(value: 'YEAR', label: Text('Năm')),
                      ],
                      selected: {ctrl.reportGranularity},
                      onSelectionChanged: (v) => ctrl.setReportGranularity(v.first),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () => showManualCashModal(context, ctrl, 'IN'),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Phiếu Thu'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () => showManualCashModal(context, ctrl, 'OUT'),
                          icon: const Icon(Icons.remove_rounded, size: 17),
                          label: const Text('Phiếu Chi'),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Xuất file Excel / CSV',
                          onSelected: (type) async {
                            final periodTag = '${gran}_$anchor';
                            String msg;
                            if (type == 'orders') {
                              msg = await CsvExporter.exportOrdersCsv(filteredAllOrders, periodTag);
                            } else if (type == 'cash') {
                              msg = await CsvExporter.exportCashflowCsv(filteredCash, periodTag);
                            } else {
                              msg = await CsvExporter.exportHouseholdsDebtCsv(ctrl.households);
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(msg),
                                backgroundColor: const Color(0xFF0F766E),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'orders', child: Text('📊 Xuất Sổ Đơn Hàng (CSV)')),
                            PopupMenuItem(value: 'cash', child: Text('📒 Xuất Sổ Quỹ Thu Chi (CSV)')),
                            PopupMenuItem(value: 'debt', child: Text('👨‍👩‍👧‍👦 Xuất Công Nợ Hộ GĐ (CSV)')),
                          ],
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: colors.primary.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.download_rounded,
                                  size: 17,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Xuất Excel',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: colors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Kỳ trước',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => _shiftPeriod(-1),
                    ),
                    InkWell(
                      onTap: _pickAnchorDate,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_today, size: 15),
                            const SizedBox(width: 6),
                            Text(
                              _formatPeriodLabel(anchor, gran),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (anchor != AppFormatters.todayIsoDate())
                          TextButton(
                            onPressed: () => ctrl.setReportAnchorDate(AppFormatters.todayIsoDate()),
                            child: const Text('Hôm nay', style: TextStyle(fontSize: 12)),
                          ),
                        IconButton(
                          tooltip: 'Kỳ sau',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => _shiftPeriod(1),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: gap),

        ResponsiveKpiGrid(
          maxColumns: 3,
          minItemWidth: 175,
          spacing: gap,
          children: [
            ModernKpiCard(
              label: 'Doanh thu bán hàng',
              value: AppFormatters.formatVnd(totalRev),
              subtitle: '${filteredSaleOrders.length} đơn bán',
              icon: Icons.trending_up_rounded,
              accentColor: colors.primary,
              accentBg: colors.primaryContainer.withValues(alpha: 0.7),
            ),
            ModernKpiCard(
              label: 'Lãi gộp',
              value: ctrl.isOwner ? AppFormatters.formatVnd(grossProfit) : 'Ẩn',
              subtitle: ctrl.isOwner
                  ? 'Vốn: ${AppFormatters.formatVnd(totalCogs)}'
                  : 'Chỉ hiển thị với Chủ hộ',
              icon: Icons.savings_rounded,
              accentColor: semantic.success,
              accentBg: semantic.successBg,
            ),
            ModernKpiCard(
              label: 'Lãi ròng ước tính',
              value: ctrl.isOwner ? AppFormatters.formatVnd(netProfit) : 'Ẩn',
              subtitle: ctrl.isOwner
                  ? 'Chi phí: ${AppFormatters.formatVnd(operatingExpense)}'
                  : 'Chỉ hiển thị với Chủ hộ',
              icon: netProfit >= 0
                  ? Icons.auto_graph_rounded
                  : Icons.warning_amber_rounded,
              accentColor: netProfit >= 0 ? semantic.success : semantic.danger,
              accentBg: netProfit >= 0 ? semantic.successBg : semantic.dangerBg,
            ),
            ModernKpiCard(
              label: 'Tiền vào',
              value: AppFormatters.formatVnd(cashIn),
              subtitle: 'Tổng thu trong kỳ',
              icon: Icons.south_west_rounded,
              accentColor: semantic.info,
              accentBg: semantic.infoBg,
            ),
            ModernKpiCard(
              label: 'Tiền ra',
              value: AppFormatters.formatVnd(cashOut),
              subtitle: 'Thuần: ${AppFormatters.formatVnd(netCash)}',
              icon: Icons.north_east_rounded,
              accentColor: semantic.danger,
              accentBg: semantic.dangerBg,
            ),
            ModernKpiCard(
              label: 'Số dư quỹ hiện tại',
              value: AppFormatters.formatVnd(ctrl.totalCashBalance),
              subtitle: 'Quỹ tiền mặt & ngân hàng',
              icon: Icons.account_balance_wallet_rounded,
              accentColor: semantic.warning,
              accentBg: semantic.warningBg,
            ),
          ],
        ),
        SizedBox(height: gap),

        // Dynamic Category Revenue Breakdown
        Card(
          child: Padding(
            padding: cardPad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '📊 Tỷ Trọng Doanh Thu Theo Danh Mục Gốc',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const Divider(),
                if (roots.isEmpty && otherCatRev == 0)
                  const Text('Chưa có danh mục gốc nào.', style: TextStyle(fontSize: 12, color: Colors.grey))
                else ...[
                  ...roots.map((r) {
                    final catRev = filteredSaleOrders
                        .where((o) => o.categoryRootId == r.id)
                        .fold<int>(0, (s, o) => s + o.totalAmount);
                    final pct = totalRev > 0 ? (catRev / totalRev) : 0.0;
                    return _buildCategoryProgressRow('${r.icon} ${r.name}', catRev, pct);
                  }),
                  if (otherCatRev > 0)
                    _buildCategoryProgressRow(
                      '📦 Khác / Chưa phân loại',
                      otherCatRev,
                      totalRev > 0 ? (otherCatRev / totalRev) : 0.0,
                    ),
                ],
              ],
            ),
          ),
        ),
        SizedBox(height: gap),

        ResponsiveTwoPane(
          left: ordersCard,
          right: cashflowCard,
          leftFlex: 1,
          rightFlex: 1,
          gap: gap,
        ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryProgressRow(String label, int rev, double pct) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${AppFormatters.formatVnd(rev)} (${(pct * 100).round()}%)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: pct.clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }
}
