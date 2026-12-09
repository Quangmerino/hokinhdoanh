import '../models/market_price_model.dart';
import 'api_client.dart';
import 'api_constants.dart';

class MarketPriceApiService {
  final ApiClient apiClient;

  MarketPriceApiService({required this.apiClient});

  /// Lấy bản tin giá thị trường hàng ngày theo khu vực từ Backend
  Future<MarketPriceFeed> getDailyPrices({
    String? region,
    String? province,
    String? category,
  }) async {
    final query = <String, dynamic>{};
    if (region != null && region.isNotEmpty) query['region'] = region;
    if (province != null && province.isNotEmpty) query['province'] = province;
    if (category != null && category.isNotEmpty && category != 'ALL') {
      query['category'] = category;
    }

    final response = await apiClient.get(
      ApiConstants.marketPrices,
      queryParams: query,
    );
    return MarketPriceFeed.fromJson(response as Map<String, dynamic>);
  }
}
