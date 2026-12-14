/// Tổng hợp số liệu tài chính & công nợ theo ngày (dùng cho Chốt két hôm nay & Báo cáo 6h sáng).
class DailyReportSummary {
  final String dateIso;
  final int saleOrderCount;
  final int purchaseOrderCount;
  final int totalRevenue;
  final int totalCogs;
  final int grossProfit;
  final int operatingExpense;
  final int netProfit;
  final int newDebtAmount;
  final int debtCollectedAmount;
  final int cashIn;
  final int bankIn;
  final int cashOut;
  final int totalCurrentHouseholdDebt;

  const DailyReportSummary({
    required this.dateIso,
    required this.saleOrderCount,
    required this.purchaseOrderCount,
    required this.totalRevenue,
    required this.totalCogs,
    required this.grossProfit,
    required this.operatingExpense,
    required this.netProfit,
    required this.newDebtAmount,
    required this.debtCollectedAmount,
    required this.cashIn,
    required this.bankIn,
    required this.cashOut,
    required this.totalCurrentHouseholdDebt,
  });

  int get netCashDrawer => cashIn - cashOut;

  String get displayDate {
    final parsed = DateTime.tryParse(dateIso);
    if (parsed == null) return dateIso;
    final d = parsed.day.toString().padLeft(2, '0');
    final m = parsed.month.toString().padLeft(2, '0');
    return '$d/$m/${parsed.year}';
  }
}
