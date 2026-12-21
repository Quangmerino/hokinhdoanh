import '../models/user_model.dart';
import 'api_client.dart';
import 'api_constants.dart';

class AuthApiService {
  final ApiClient apiClient;

  AuthApiService({required this.apiClient});

  Map<String, dynamic> _sessionFrom(dynamic response, {String fallbackStoreName = ''}) {
    final map = response as Map<String, dynamic>;
    final token = map['accessToken'] as String?;
    if (token != null) apiClient.setAccessToken(token);
    return {
      'user': UserModel.fromApi(
        map['user'] as Map<String, dynamic>,
        fallbackStoreName: fallbackStoreName,
      ),
      'accessToken': token,
      'message': map['message'] as String? ?? '',
    };
  }

  /// Gửi mã OTP 6 số tới Email để xác thực trước khi đăng ký
  Future<Map<String, dynamic>> sendRegisterOtp({
    required String email,
    String? phone,
  }) async {
    final response = await apiClient.post(
      ApiConstants.registerSendOtp,
      body: {
        'email': email.trim().toLowerCase(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
    );
    final map = response as Map<String, dynamic>;
    return {
      'success': map['success'] as bool? ?? true,
      'destination': map['destination'] as String? ?? email.trim().toLowerCase(),
      'message': map['message'] as String? ?? 'Mã xác thực đã được gửi tới Email của bạn.',
      'simulatedOtp': map['simulatedOtp'] as String? ?? '',
    };
  }

  /// Đăng ký tài khoản chủ hộ kinh doanh (kèm mã OTP Email)
  Future<Map<String, dynamic>> register({
    required String fullName,
    required String storeName,
    required String phone,
    required String email,
    required String password,
    required String otpCode,
    String recoveryChannel = 'email',
  }) async {
    final response = await apiClient.post(
      ApiConstants.register,
      body: {
        'fullName': fullName.trim(),
        'storeName': storeName.trim(),
        'phone': phone.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'otpCode': otpCode.trim(),
        'recoveryChannel': recoveryChannel,
      },
    );
    return _sessionFrom(response, fallbackStoreName: storeName);
  }

  /// Đăng nhập bằng SĐT hoặc Email
  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final response = await apiClient.post(
      ApiConstants.login,
      body: {'identifier': identifier.trim(), 'password': password},
    );
    return _sessionFrom(response);
  }

  /// Hồ sơ tài khoản hiện tại
  Future<UserModel> getProfile() async {
    final response = await apiClient.get(ApiConstants.me);
    return UserModel.fromApi(response as Map<String, dynamic>);
  }

  /// Danh sách tài khoản Người bán dùng chung cửa hàng (chỉ Chủ hộ)
  Future<List<UserModel>> getStaffList() async {
    final response = await apiClient.get(ApiConstants.staff);
    if (response is Map<String, dynamic> && response['staff'] is List) {
      return (response['staff'] as List)
          .whereType<Map>()
          .map((m) => UserModel.fromApi({'role': 'STAFF', ...Map<String, dynamic>.from(m)}))
          .toList();
    }
    return [];
  }

  /// Chủ hộ tạo tài khoản Người bán
  Future<UserModel> createStaff({
    required String fullName,
    required String phone,
    required String password,
  }) async {
    final response = await apiClient.post(
      ApiConstants.staff,
      body: {'fullName': fullName.trim(), 'phone': phone.trim(), 'password': password},
    );
    final map = response as Map<String, dynamic>;
    final m = (map['staff'] as Map<String, dynamic>?) ?? map;
    return UserModel.fromApi({'role': 'STAFF', 'fullName': fullName, 'phone': phone, ...m});
  }

  Future<void> deleteStaff(int staffId) async {
    await apiClient.delete('${ApiConstants.staff}/$staffId');
  }

  /// Gửi OTP khôi phục mật khẩu qua Email. Máy chủ luôn trả phản hồi chung để không lộ tài khoản.
  Future<Map<String, dynamic>> sendRecoveryOtp({
    required String identifier,
    String channel = 'email',
  }) async {
    final response = await apiClient.post(
      ApiConstants.sendRecoveryOtp,
      body: {'identifier': identifier.trim(), 'channel': channel.toLowerCase()},
    );
    final map = response as Map<String, dynamic>;
    return {
      'success': map['success'] as bool? ?? true,
      'target': map['target'] as String? ?? identifier,
      'message': map['message'] as String? ?? '',
      // Chỉ có ở môi trường thử nghiệm, production không trả mã
      'simulatedOtp': map['simulatedOtp'] as String? ?? '',
    };
  }

  Future<Map<String, dynamic>> verifyRecoveryOtp({
    required String identifier,
    required String code,
  }) async {
    final response = await apiClient.post(
      ApiConstants.verifyRecoveryOtp,
      body: {'identifier': identifier.trim(), 'code': code.trim()},
    );
    final map = response as Map<String, dynamic>;
    return {
      'success': map['success'] as bool? ?? true,
      'message': map['message'] as String? ?? '',
    };
  }

  Future<Map<String, dynamic>> resetPassword({
    required String identifier,
    required String code,
    required String newPassword,
  }) async {
    final response = await apiClient.post(
      ApiConstants.resetPassword,
      body: {'identifier': identifier.trim(), 'code': code.trim(), 'newPassword': newPassword},
    );
    final map = response as Map<String, dynamic>;
    return {
      'success': map['success'] as bool? ?? true,
      'message': map['message'] as String? ?? 'Đổi mật khẩu thành công',
    };
  }
}
