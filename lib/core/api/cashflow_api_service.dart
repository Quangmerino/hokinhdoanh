import '../models/cash_tx_model.dart';
import '../models/daily_report_summary.dart';
import 'api_client.dart';
import 'api_constants.dart';

class CashflowApiService {
  final ApiClient apiClient;

  CashflowApiService({required this.apiClient});

  /// Lấy danh sách giao dịch dòng tiền thu chi
  Future<List<CashTxModel>> getCashTransactions({
    String? startDate,
    String? endDate,
    int page = 1,
    int limit = 50,
  }) async {
    final query = <String, dynamic>{'page': page, 'limit': limit};
    if (startDate != null && startDate.isNotEmpty) query['startDate'] = startDate;
    if (endDate != null && endDate.isNotEmpty) query['endDate'] = endDate;

    final response = await apiClient.get(ApiConstants.cashflow, queryParams: query);
    if (response is Map<String, dynamic> && response['items'] is List) {
      return (response['items'] as List)
          .whereType<Map>()
          .map((m) => CashTxModel.fromApi(Map<String, dynamic>.from(m)))
          .toList();
    }
    return [];
  }

  /// Tổng tồn quỹ (tiền mặt + ngân hàng) do máy chủ tính trên toàn bộ phiếu
  Future<int?> getFundBalance() async {
    final response = await apiClient.get('${ApiConstants.cashflow}/balance');
    if (response is Map<String, dynamic>) {
      final bal = response['totalFundBalance'];
      if (bal is num) return bal.toInt();
    }
    return null;
  }

  /// Ghi nhận phiếu thu / chi thủ công
  Future<CashTxModel> createCashTransaction(CashTxModel tx) async {
    final response = await apiClient.post(
      ApiConstants.cashflow,
      body: {
        'flow': tx.flow,
        'category': tx.category,
        'method': tx.method,
        'amount': tx.amount,
        'note': tx.note,
        'dateStr': tx.dateStr,
      },
    );
    final map = response as Map<String, dynamic>;
    final txMap = (map['transaction'] as Map<String, dynamic>?) ?? map;
    return CashTxModel.fromApi(txMap);
  }

  /// Chốt két: đối chiếu tiền mặt đếm thực tế với số trên hệ thống
  Future<CloseDrawerResult> closeDrawer({required int countedCash, String? note}) async {
    final response = await apiClient.post(
      ApiConstants.closeDrawer,
      body: {
        'countedCash': countedCash,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return CloseDrawerResult.fromApi(response as Map<String, dynamic>);
  }

  /// Báo cáo lãi lỗ & dòng tiền theo kỳ (máy chủ tổng hợp)
  Future<PeriodReportSummary> getPeriodSummary({
    required String startDate,
    required String endDate,
  }) async {
    final response = await apiClient.get(
      ApiConstants.reportsSummary,
      queryParams: {'startDate': startDate, 'endDate': endDate},
    );
    return PeriodReportSummary.fromApi(response as Map<String, dynamic>);
  }
}
