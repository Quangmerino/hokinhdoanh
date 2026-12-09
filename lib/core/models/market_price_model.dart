class MarketPriceSource {
  final String name;
  final String url;

  const MarketPriceSource({
    required this.name,
    required this.url,
  });

  factory MarketPriceSource.fromJson(Map<String, dynamic> map) {
    return MarketPriceSource(
      name: map['name'] as String? ?? '',
      url: map['url'] as String? ?? '',
    );
  }
}

class MarketPriceItem {
  final String id;
  final String name;
  final String category;
  final String unit;
  final int minPrice;
  final int maxPrice;
  final int avgPrice;
  final int changeAmount;
  final double changePercent;
  final String trend; // 'UP', 'DOWN', 'STABLE'
  final String sourceName;
  final String sourceUrl;
  final String note;

  const MarketPriceItem({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.minPrice,
    required this.maxPrice,
    required this.avgPrice,
    required this.changeAmount,
    required this.changePercent,
    required this.trend,
    required this.sourceName,
    required this.sourceUrl,
    required this.note,
  });

  factory MarketPriceItem.fromJson(Map<String, dynamic> map) {
    return MarketPriceItem(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      category: map['category'] as String? ?? '',
      unit: map['unit'] as String? ?? '',
      minPrice: (map['minPrice'] as num?)?.toInt() ?? 0,
      maxPrice: (map['maxPrice'] as num?)?.toInt() ?? 0,
      avgPrice: (map['avgPrice'] as num?)?.toInt() ?? 0,
      changeAmount: (map['changeAmount'] as num?)?.toInt() ?? 0,
      changePercent: (map['changePercent'] as num?)?.toDouble() ?? 0.0,
      trend: map['trend'] as String? ?? 'STABLE',
      sourceName: map['sourceName'] as String? ?? '',
      sourceUrl: map['sourceUrl'] as String? ?? '',
      note: map['note'] as String? ?? '',
    );
  }
}

class MarketPriceFeed {
  final String region;
  final String regionLabel;
  final String province;
  final String updatedDate;
  final String updatedAt;
  final String summaryHeadline;
  final List<MarketPriceSource> sources;
  final List<MarketPriceItem> items;

  const MarketPriceFeed({
    required this.region,
    required this.regionLabel,
    required this.province,
    required this.updatedDate,
    required this.updatedAt,
    required this.summaryHeadline,
    required this.sources,
    required this.items,
  });

  factory MarketPriceFeed.fromJson(Map<String, dynamic> map) {
    final rawSources = map['sources'] as List<dynamic>? ?? [];
    final rawItems = map['items'] as List<dynamic>? ?? [];
    return MarketPriceFeed(
      region: map['region'] as String? ?? 'SOUTH',
      regionLabel: map['regionLabel'] as String? ?? 'Miền Nam',
      province: map['province'] as String? ?? 'TP. Hồ Chí Minh',
      updatedDate: map['updatedDate'] as String? ?? '',
      updatedAt: map['updatedAt'] as String? ?? '',
      summaryHeadline: map['summaryHeadline'] as String? ?? '',
      sources: rawSources
          .map((e) => MarketPriceSource.fromJson(e as Map<String, dynamic>))
          .toList(),
      items: rawItems
          .map((e) => MarketPriceItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
