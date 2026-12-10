import 'package:flutter/material.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/utils/csv_exporter.dart';
import '../../core/utils/formatters.dart';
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
    final width = MediaQuery.sizeOf(context).width;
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

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Granularity & Period Navigation Bar
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => showManualCashModal(context, ctrl, 'IN'),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Phiếu Thu'),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => showManualCashModal(context, ctrl, 'OUT'),
                          icon: const Icon(Icons.remove, size: 16),
                          label: const Text('Phiếu Chi'),
                        ),
                        const SizedBox(width: 6),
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
                          child: Chip(
                            visualDensity: VisualDensity.compact,
                            avatar: const Icon(Icons.download, size: 15),
                            label: const Text('Xuất Excel', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
        const SizedBox(height: 12),

        // 6 KPI Cards (Responsive 2 cols mobile / 3 cols wide)
        GridView.count(
          crossAxisCount: width >= 840 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: width >= 840 ? 2.1 : 1.55,
          children: [
            _buildKpiBox(
              context,
              '1. Doanh Thu Bán Hàng',
              '${AppFormatters.formatVnd(totalRev)}\n(${filteredSaleOrders.length} đơn)',
              isDark ? Colors.teal.shade300 : Colors.teal.shade900,
            ),
            _buildKpiBox(
              context,
              '2. Lãi Gộp (DT - Giá vốn)',
              ctrl.isOwner
                  ? '${AppFormatters.formatVnd(grossProfit)}\n(Vốn: ${AppFormatters.formatVnd(totalCogs)})'
                  : 'Chỉ hiển thị với Chủ hộ',
              isDark ? Colors.green.shade300 : Colors.green.shade700,
            ),
            _buildKpiBox(
              context,
              '3. Lãi Ròng Ước Tính',
              ctrl.isOwner
                  ? '${AppFormatters.formatVnd(netProfit)}\n(Chi phí: ${AppFormatters.formatVnd(operatingExpense)})'
                  : 'Chỉ hiển thị với Chủ hộ',
              netProfit >= 0
                  ? (isDark ? Colors.lightGreenAccent : Colors.green.shade800)
                  : (isDark ? Colors.redAccent : Colors.red.shade700),
            ),
            _buildKpiBox(
              context,
              '4. Dòng Tiền VÀO',
              AppFormatters.formatVnd(cashIn),
              isDark ? Colors.blue.shade300 : Colors.blue.shade700,
            ),
            _buildKpiBox(
              context,
              '5. Dòng Tiền RA',
              '${AppFormatters.formatVnd(cashOut)}\n(Thuần: ${AppFormatters.formatVnd(netCash)})',
              isDark ? Colors.red.shade300 : Colors.red.shade700,
            ),
            _buildKpiBox(
              context,
              '6. Tồn Quỹ Hiện Tại',
              AppFormatters.formatVnd(ctrl.totalCashBalance),
              isDark ? Colors.amberAccent : Colors.amber.shade900,
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Dynamic Category Revenue Breakdown
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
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
        const SizedBox(height: 12),

        // Lịch Sử Hóa Đơn Bán & Nhập Hàng (Hỗ trợ gửi Zalo VietQR & Hủy/Hoàn đơn)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                    padding: EdgeInsets.all(16),
                    child: Center(child: Text('Chưa có hóa đơn bán/nhập nào trong kỳ này.')),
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
        ),
        const SizedBox(height: 12),

        // Cashflow Ledger
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('Chưa có giao dịch dòng tiền nào trong kỳ này.')),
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
        ),
      ],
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

  Widget _buildKpiBox(BuildContext context, String title, String value, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF152238) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black54),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}
