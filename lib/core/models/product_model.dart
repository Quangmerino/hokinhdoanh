class ProductModel {
  /// Ngưỡng cảnh báo tồn kho thấp dùng thống nhất toàn ứng dụng.
  static const double lowStockThreshold = 10;
  final int id;
  final String sku;
  final String name;
  final int categoryId;
  final int primarySupplierId;
  final List<int> supplierIds;
  final String baseUnit;
  final double stockQty;
  final double minStock;
  final int costPrice;
  final int retailPrice;
  final String packUnitName;
  final double packRate;
  final int packPrice;
  final bool trackReturnableShell;
  final String specNote;
  final String? expiryDate; // YYYY-MM-DD (tùy chọn)

  const ProductModel({
    required this.id,
    required this.sku,
    required this.name,
    required this.categoryId,
    this.primarySupplierId = 0,
    this.supplierIds = const [],
    required this.baseUnit,
    this.stockQty = 0,
    this.minStock = 5,
    this.costPrice = 0,
    required this.retailPrice,
    this.packUnitName = '',
    this.packRate = 1,
    this.packPrice = 0,
    this.trackReturnableShell = false,
    this.specNote = '',
    this.expiryDate,
  });

  bool get isOutOfStock => stockQty <= 0;
  bool get isLowStock => stockQty < lowStockThreshold;

  int? get daysUntilExpiry {
    if (expiryDate == null || expiryDate!.trim().isEmpty) return null;
    final exp = DateTime.tryParse(expiryDate!.trim());
    if (exp == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expDay = DateTime(exp.year, exp.month, exp.day);
    return expDay.difference(today).inDays;
  }

  bool get isExpired {
    final d = daysUntilExpiry;
    return d != null && d < 0;
  }

  bool get isExpiringSoon {
    final d = daysUntilExpiry;
    return d != null && d <= 30;
  }

  bool get hasPackUnit => packUnitName.trim().isNotEmpty && packRate > 0;

  String get formattedStock {
    if (hasPackUnit && packRate != 1.0) {
      if (packRate > 1.0) {
        int fullPacks = (stockQty / packRate).floor();
        double rem = double.parse((stockQty - fullPacks * packRate).toStringAsFixed(1));
        if (rem >= packRate) {
          fullPacks += 1;
          rem = 0;
        }
        if (rem > 0) {
          return '$stockQty $baseUnit ($fullPacks $packUnitName + $rem $baseUnit)';
        }
        return '$stockQty $baseUnit ($fullPacks $packUnitName)';
      } else {
        final totalSubUnits = double.parse((stockQty / packRate).toStringAsFixed(1));
        final subLabel = totalSubUnits % 1 == 0 ? totalSubUnits.toInt().toString() : totalSubUnits.toString();
        return '$stockQty $baseUnit (~$subLabel $packUnitName)';
      }
    }
    return '$stockQty $baseUnit';
  }

  ProductModel copyWith({
    String? sku,
    String? name,
    int? categoryId,
    int? primarySupplierId,
    List<int>? supplierIds,
    String? baseUnit,
    double? stockQty,
    double? minStock,
    int? costPrice,
    int? retailPrice,
    String? packUnitName,
    double? packRate,
    int? packPrice,
    bool? trackReturnableShell,
    String? specNote,
    String? expiryDate,
  }) {
    return ProductModel(
      id: id,
      sku: sku ?? this.sku,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      primarySupplierId: primarySupplierId ?? this.primarySupplierId,
      supplierIds: supplierIds ?? this.supplierIds,
      baseUnit: baseUnit ?? this.baseUnit,
      stockQty: stockQty ?? this.stockQty,
      minStock: minStock ?? this.minStock,
      costPrice: costPrice ?? this.costPrice,
      retailPrice: retailPrice ?? this.retailPrice,
      packUnitName: packUnitName ?? this.packUnitName,
      packRate: packRate ?? this.packRate,
      packPrice: packPrice ?? this.packPrice,
      trackReturnableShell: trackReturnableShell ?? this.trackReturnableShell,
      specNote: specNote ?? this.specNote,
      expiryDate: expiryDate ?? this.expiryDate,
    );
  }
}
