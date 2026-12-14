import '../models/order_record_model.dart';
import 'api_client.dart';
import 'api_constants.dart';

class CheckoutResult {
  final OrderRecordModel? order;
  final bool duplicate;
  final List<int> oversoldProductIds;

  const CheckoutResult({
    this.order,
    this.duplicate = false,
    this.oversoldProductIds = const [],
  });
}

class OrderApiService {
  final ApiClient apiClient;

  OrderApiService({required this.apiClient});

  /// Thanh toán đơn hàng POS. [clientUuid] là khóa chống ghi trùng khi gửi lại.
  Future<CheckoutResult> checkout({
    required String orderType, // 'SALE' or 'PURCHASE'
    required List<Map<String, dynamic>> items,
    required String clientUuid,
    int discount = 0,
    required int paidAmount,
    String paymentMethod = 'CASH',
    int? householdId,
    String? buyerMemberName,
    int? supplierId,
    int containerOwedDelta = 0,
    String note = '',
    String? dateStr,
  }) async {
    final response = await apiClient.post(
      ApiConstants.checkout,
      body: {
        'orderType': orderType,
        'items': items,
        'clientUuid': clientUuid,
        'discount': discount,
        'paidAmount': paidAmount,
        'paymentMethod': paymentMethod,
        'householdId': householdId,
        'buyerMemberName': buyerMemberName,
        'supplierId': supplierId,
        'containerOwedDelta': containerOwedDelta,
        'note': note,
        'dateStr': dateStr,
      },
    );

    final map = response is Map<String, dynamic> ? response : <String, dynamic>{};
    final orderMap = map['order'];
    final oversold = (map['oversoldProductIds'] as List<dynamic>? ?? const [])
        .map((e) => (e as num).toInt())
        .toList();
    return CheckoutResult(
      order: orderMap is Map
          ? OrderRecordModel.fromApi(Map<String, dynamic>.from(orderMap))
          : null,
      duplicate: map['duplicate'] == true,
      oversoldProductIds: oversold,
    );
  }

  /// Lấy danh sách đơn hàng (máy chủ đã loại đơn đã hủy)
  Future<List<OrderRecordModel>> getOrders({
    String? orderType,
    String? startDate,
    String? endDate,
    int page = 1,
    int limit = 50,
  }) async {
    final query = <String, dynamic>{'page': page, 'limit': limit};
    if (orderType != null && orderType.isNotEmpty) query['orderType'] = orderType;
    if (startDate != null && startDate.isNotEmpty) query['startDate'] = startDate;
    if (endDate != null && endDate.isNotEmpty) query['endDate'] = endDate;

    final response = await apiClient.get(ApiConstants.orders, queryParams: query);
    if (response is Map<String, dynamic> && response['orders'] is List) {
      return (response['orders'] as List)
          .whereType<Map>()
          .map((m) => OrderRecordModel.fromApi(Map<String, dynamic>.from(m)))
          .where((o) => !o.isCancelled)
          .toList();
    }
    return [];
  }

  /// Hủy đơn: máy chủ hoàn kho, công nợ, vỏ và tiền theo đúng phương thức gốc
  Future<void> cancelOrder(int id) async {
    await apiClient.post('${ApiConstants.orders}/$id/cancel');
  }
}
