class CashTxModel {
  final int id;
  final String dateStr;
  final String flow; // 'IN' or 'OUT'
  /// 'SALE_CASH', 'DEBT_COLLECTION', 'PURCHASE_PAY', 'SUPPLIER_DEBT_PAY',
  /// 'OPERATING_EXPENSE', 'OTHER_IN', 'ORDER_REFUND', 'CASH_COUNT_ADJUST'
  final String category;
  final String method; // 'CASH' or 'BANK'
  final int amount;
  final String note;

  const CashTxModel({
    required this.id,
    required this.dateStr,
    required this.flow,
    required this.category,
    required this.method,
    required this.amount,
    required this.note,
  });

  factory CashTxModel.fromApi(Map<String, dynamic> map) => CashTxModel(
        id: (map['id'] as num?)?.toInt() ?? 0,
        dateStr: map['dateStr'] as String? ?? '',
        flow: map['flow'] as String? ?? 'IN',
        category: map['category'] as String? ?? '',
        method: map['method'] as String? ?? 'CASH',
        amount: (map['amount'] as num?)?.toInt() ?? 0,
        note: map['note'] as String? ?? '',
      );
}
