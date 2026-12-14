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

  String get displayDate {
    final parsed = DateTime.tryParse(dateIso);
    if (parsed == null) return dateIso;
    final d = parsed.day.toString().padLeft(2, '0');
    final m = parsed.month.toString().padLeft(2, '0');
    return '$d/$m/${parsed.year}';
  }
}

/// Báo cáo theo kỳ do máy chủ tổng hợp trên toàn bộ dữ liệu (không bị giới hạn số bản ghi).
class PeriodReportSummary {
  final String startDate;
  final String endDate;
  final int revenue;
  final int cogs;
  final int grossProfit;
  final int operatingExpense;
  final int netProfit;
  final int cashIn;
  final int cashOut;
  final int netCash;
  final int saleCount;
  final int purchaseCount;

  const PeriodReportSummary({
    required this.startDate,
    required this.endDate,
    required this.revenue,
    required this.cogs,
    required this.grossProfit,
    required this.operatingExpense,
    required this.netProfit,
    required this.cashIn,
    required this.cashOut,
    required this.netCash,
    required this.saleCount,
    required this.purchaseCount,
  });

  factory PeriodReportSummary.fromApi(Map<String, dynamic> m) {
    int i(String k) => (m[k] as num?)?.toInt() ?? 0;
    return PeriodReportSummary(
      startDate: m['startDate'] as String? ?? '',
      endDate: m['endDate'] as String? ?? '',
      revenue: i('revenue'),
      cogs: i('cogs'),
      grossProfit: i('grossProfit'),
      operatingExpense: i('operatingExpense'),
      netProfit: i('netProfit'),
      cashIn: i('cashIn'),
      cashOut: i('cashOut'),
      netCash: i('netCash'),
      saleCount: i('saleCount'),
      purchaseCount: i('purchaseCount'),
    );
  }
}

/// Kết quả chốt két cuối ca.
class CloseDrawerResult {
  final int systemCash;
  final int countedCash;
  final int difference;
  final bool adjusted;

  const CloseDrawerResult({
    required this.systemCash,
    required this.countedCash,
    required this.difference,
    required this.adjusted,
  });

  factory CloseDrawerResult.fromApi(Map<String, dynamic> m) => CloseDrawerResult(
        systemCash: (m['systemCash'] as num?)?.toInt() ?? 0,
        countedCash: (m['countedCash'] as num?)?.toInt() ?? 0,
        difference: (m['difference'] as num?)?.toInt() ?? 0,
        adjusted: m['adjusted'] == true,
      );
}
