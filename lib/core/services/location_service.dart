import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationResult {
  final bool granted;
  final String region; // NORTH, CENTRAL, SOUTH, HIGHLANDS
  final String province;
  final String? errorMessage;

  const LocationResult({
    required this.granted,
    required this.region,
    required this.province,
    this.errorMessage,
  });
}

/// Dịch vụ xác định vị trí GPS (Android, iOS, Web) và ánh xạ sang Tỉnh/Thành phố & Khu vực Việt Nam
class LocationService {
  static String mapProvinceToRegion(String province) {
    final p = province.toLowerCase();
    if (p.contains('đắk') ||
        p.contains('dak') ||
        p.contains('gia lai') ||
        p.contains('kon tum') ||
        p.contains('lâm đồng') ||
        p.contains('lam dong') ||
        p.contains('đà lạt')) {
      return 'HIGHLANDS';
    }
    if (p.contains('hà nội') ||
        p.contains('ha noi') ||
        p.contains('hanoi') ||
        p.contains('hải phòng') ||
        p.contains('hai phong') ||
        p.contains('quảng ninh') ||
        p.contains('bắc ninh') ||
        p.contains('thái nguyên') ||
        p.contains('nam định') ||
        p.contains('hải dương') ||
        p.contains('hưng yên') ||
        p.contains('vĩnh phúc') ||
        p.contains('bắc giang') ||
        p.contains('lào cai') ||
        p.contains('ninh bình') ||
        p.contains('thái bình') ||
        p.contains('phú thọ')) {
      return 'NORTH';
    }
    if (p.contains('đà nẵng') ||
        p.contains('da nang') ||
        p.contains('huế') ||
        p.contains('hue') ||
        p.contains('nghệ an') ||
        p.contains('thanh hóa') ||
        p.contains('hà tĩnh') ||
        p.contains('quảng bình') ||
        p.contains('quảng trị') ||
        p.contains('quảng nam') ||
        p.contains('quảng ngãi') ||
        p.contains('bình định') ||
        p.contains('phú yên') ||
        p.contains('khánh hòa') ||
        p.contains('nha trang') ||
        p.contains('ninh thuận') ||
        p.contains('bình thuận')) {
      return 'CENTRAL';
    }
    return 'SOUTH';
  }

  static String regionDisplayName(String region) {
    switch (region.toUpperCase()) {
      case 'NORTH':
        return 'Miền Bắc';
      case 'CENTRAL':
        return 'Miền Trung';
      case 'HIGHLANDS':
        return 'Tây Nguyên';
      case 'SOUTH':
      default:
        return 'Miền Nam';
    }
  }

  Future<LocationResult> detectUserLocation({bool requestPermission = true}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          granted: false,
          region: 'SOUTH',
          province: 'TP. Hồ Chí Minh',
          errorMessage: 'Dịch vụ định vị (GPS) trên thiết bị đang tắt.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationResult(
          granted: false,
          region: 'SOUTH',
          province: 'TP. Hồ Chí Minh',
          errorMessage: 'Bạn chưa cấp quyền chia sẻ vị trí. Bạn vẫn có thể chọn khu vực thủ công.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );

      // Reverse geocoding miễn phí, hỗ trợ đa nền tảng (Web/Android/iOS) không cần API key
      String province = _estimateProvinceFromCoords(pos.latitude, pos.longitude);
      try {
        final uri = Uri.https(
          'api.bigdatacloud.net',
          '/data/reverse-geocode-client',
          {
            'latitude': pos.latitude.toStringAsFixed(4),
            'longitude': pos.longitude.toStringAsFixed(4),
            'localityLanguage': 'vi',
          },
        );
        final res = await http.get(uri).timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
          final principal = (data['principalSubdivision'] as String?)?.trim() ?? '';
          final city = (data['city'] as String?)?.trim() ?? '';
          if (principal.isNotEmpty) {
            province = principal;
          } else if (city.isNotEmpty) {
            province = city;
          }
        }
      } catch (_) {
        // Fallback bằng tọa độ vĩ độ/kinh độ Việt Nam nếu reverse-geocode bị chặn mạng
      }

      final region = mapProvinceToRegion(province);
      return LocationResult(
        granted: true,
        region: region,
        province: province,
      );
    } catch (e) {
      return LocationResult(
        granted: false,
        region: 'SOUTH',
        province: 'TP. Hồ Chí Minh',
        errorMessage: 'Không thể lấy vị trí tự động: $e',
      );
    }
  }

  /// Ước lượng vùng/tỉnh tại Việt Nam từ tọa độ GPS làm phương án dự phòng
  String _estimateProvinceFromCoords(double lat, double lng) {
    if (lat >= 19.5) return 'Hà Nội';
    if (lat >= 14.5) return 'Đà Nẵng';
    if (lat >= 11.4 && lng >= 107.2 && lng <= 108.8) return 'Đắk Lắk';
    return 'TP. Hồ Chí Minh';
  }
}
