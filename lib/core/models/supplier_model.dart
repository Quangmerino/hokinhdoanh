class SupplierModel {
  final int id;
  final String name;
  final String phone;
  final String address;
  final int payableDebt;
  final List<int> categoryIds;

  const SupplierModel({
    required this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.payableDebt = 0,
    this.categoryIds = const [],
  });

  SupplierModel copyWith({
    String? name,
    String? phone,
    String? address,
    int? payableDebt,
    List<int>? categoryIds,
  }) {
    return SupplierModel(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      payableDebt: payableDebt ?? this.payableDebt,
      categoryIds: categoryIds ?? this.categoryIds,
    );
  }

  factory SupplierModel.fromApi(Map<String, dynamic> map) {
    final rawCatIds = map['categoryIds'] as List<dynamic>? ?? const [];
    return SupplierModel(
      id: (map['id'] as num).toInt(),
      name: map['name'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      address: map['address'] as String? ?? '',
      payableDebt: (map['payableDebt'] as num?)?.toInt() ?? 0,
      categoryIds: rawCatIds.map((e) => (e as num).toInt()).toList(),
    );
  }
}

/// Một dòng sổ cái công nợ nhà cung cấp (nhập hàng ghi nợ +, trả nợ -)
class SupplierLedgerEntry {
  final int id;
  final String dateStr;
  final String description;
  final int changeAmount;
  final int balanceAfter;
  final int? orderId;

  const SupplierLedgerEntry({
    required this.id,
    required this.dateStr,
    required this.description,
    required this.changeAmount,
    required this.balanceAfter,
    this.orderId,
  });

  factory SupplierLedgerEntry.fromApi(Map<String, dynamic> m) => SupplierLedgerEntry(
        id: (m['id'] as num?)?.toInt() ?? 0,
        dateStr: m['dateStr'] as String? ?? '',
        description: m['description'] as String? ?? '',
        changeAmount: (m['changeAmount'] as num?)?.toInt() ?? 0,
        balanceAfter: (m['balanceAfter'] as num?)?.toInt() ?? 0,
        orderId: (m['orderId'] as num?)?.toInt(),
      );
}
