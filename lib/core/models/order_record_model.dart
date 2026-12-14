class OrderLineItem {
  final int? productId;
  final String productName;
  final double quantity;
  final bool isPack;
  final double baseQty;
  final int unitPrice;
  final int lineTotal;

  const OrderLineItem({
    this.productId,
    required this.productName,
    required this.quantity,
    required this.isPack,
    required this.baseQty,
    required this.unitPrice,
    required this.lineTotal,
  });

  factory OrderLineItem.fromApi(Map<String, dynamic> map) => OrderLineItem(
        productId: (map['productId'] as num?)?.toInt(),
        productName: map['productName'] as String? ?? '',
        quantity: (map['quantity'] as num?)?.toDouble() ?? 0,
        isPack: map['isPack'] as bool? ?? false,
        baseQty: (map['baseQty'] as num?)?.toDouble() ?? 0,
        unitPrice: (map['unitPrice'] as num?)?.toInt() ?? 0,
        lineTotal: (map['lineTotal'] as num?)?.toInt() ?? 0,
      );
}

class OrderRecordModel {
  final int id;
  final String dateStr;
  final String orderType; // 'SALE' or 'PURCHASE'
  final String status; // 'COMPLETED' or 'CANCELLED'
  final int totalAmount;
  final int cogs;
  final int paidAmount;
  final int debtAmount;
  final String description;
  final String paymentMethod;
  final int? householdId;
  final int? supplierId;
  final String createdByName;
  final List<OrderLineItem> items;

  const OrderRecordModel({
    required this.id,
    required this.dateStr,
    required this.orderType,
    this.status = 'COMPLETED',
    required this.totalAmount,
    required this.cogs,
    required this.paidAmount,
    required this.debtAmount,
    required this.description,
    this.paymentMethod = 'CASH',
    this.householdId,
    this.supplierId,
    this.createdByName = '',
    this.items = const [],
  });

  bool get isSale => orderType == 'SALE';
  bool get isCancelled => status == 'CANCELLED';

  /// Đơn tạo trước khi nâng cấp không lưu chi tiết món nên không hủy hoàn tác được.
  bool get canCancel => !isCancelled && items.isNotEmpty;

  factory OrderRecordModel.fromApi(Map<String, dynamic> map) {
    final rawItems = map['items'] as List<dynamic>? ?? const [];
    return OrderRecordModel(
      id: (map['id'] as num).toInt(),
      dateStr: map['dateStr'] as String? ?? '',
      orderType: map['orderType'] as String? ?? 'SALE',
      status: map['status'] as String? ?? 'COMPLETED',
      totalAmount: (map['totalAmount'] as num?)?.toInt() ?? 0,
      cogs: (map['cogs'] as num?)?.toInt() ?? 0,
      paidAmount: (map['paidAmount'] as num?)?.toInt() ?? 0,
      debtAmount: (map['debtAmount'] as num?)?.toInt() ?? 0,
      description: map['description'] as String? ?? '',
      paymentMethod: map['paymentMethod'] as String? ?? 'CASH',
      householdId: (map['householdId'] as num?)?.toInt(),
      supplierId: (map['supplierId'] as num?)?.toInt(),
      createdByName: map['createdByName'] as String? ?? '',
      items: rawItems
          .whereType<Map>()
          .map((e) => OrderLineItem.fromApi(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
