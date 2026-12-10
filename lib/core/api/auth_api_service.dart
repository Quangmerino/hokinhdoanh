import '../models/user_model.dart';
import 'api_client.dart';
import 'api_constants.dart';

class AuthApiService {
  final ApiClient apiClient;

  AuthApiService({required this.apiClient});

  /// Đăng ký tài khoản chủ hộ kinh doanh qua API Backend
  Future<Map<String, dynamic>> register({
    required String fullName,
    required String storeName,
    required String phone,
    required String email,
    required String password,
    String recoveryChannel = 'sms',
  }) async {
    final response = await apiClient.post(
      ApiConstants.register,
      body: {
        'fullName': fullName.trim(),
        'storeName': storeName.trim(),
        'phone': phone.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'recoveryChannel': recoveryChannel,
      },
    );

    final map = response as Map<String, dynamic>;
    final userMap = map['user'] as Map<String, dynamic>;
    final token = map['accessToken'] as String?;

    if (token != null) {
      apiClient.setAccessToken(token);
    }

    final user = UserModel(
      id: userMap['id'] as int? ?? 0,
      fullName: userMap['fullName'] as String? ?? fullName,
      phone: userMap['phone'] as String? ?? phone,
      email: userMap['email'] as String? ?? email,
      passwordHash: '', // Backend không trả passwordHash vì bảo mật
      storeName: userMap['storeName'] as String? ?? storeName,
      recoveryChannel: userMap['recoveryChannel'] as String? ?? recoveryChannel,
      role: userMap['role'] as String? ?? 'OWNER',
      ownerId: (userMap['ownerId'] as num?)?.toInt(),
      createdAt: userMap['createdAt'] as String? ?? DateTime.now().toIso8601String(),
    );

    return {
      'user': user,
      'accessToken': token,
      'message': map['message'] as String? ?? 'Đăng ký thành công',
    };
  }

  /// Đăng nhập tài khoản qua SĐT hoặc Email
  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final response = await apiClient.post(
      ApiConstants.login,
      body: {
        'identifier': identifier.trim(),
        'password': password,
      },
    );

    final map = response as Map<String, dynamic>;
    final userMap = map['user'] as Map<String, dynamic>;
    final token = map['accessToken'] as String?;

    if (token != null) {
      apiClient.setAccessToken(token);
    }

    final user = UserModel(
      id: userMap['id'] as int? ?? 0,
      fullName: userMap['fullName'] as String? ?? '',
      phone: userMap['phone'] as String? ?? '',
      email: userMap['email'] as String? ?? '',
      passwordHash: '',
      storeName: userMap['storeName'] as String? ?? '',
      recoveryChannel: userMap['recoveryChannel'] as String? ?? 'sms',
      role: userMap['role'] as String? ?? 'OWNER',
      ownerId: (userMap['ownerId'] as num?)?.toInt(),
      createdAt: userMap['createdAt'] as String? ?? '',
    );

    return {
      'user': user,
      'accessToken': token,
      'message': map['message'] as String? ?? 'Đăng nhập thành công',
    };
  }

  /// Lấy thông tin tài khoản hiện tại với Bearer token
  Future<UserModel> getProfile() async {
    final response = await apiClient.get(ApiConstants.me);
    final map = response as Map<String, dynamic>;

    return UserModel(
      id: map['id'] as int? ?? 0,
      fullName: map['fullName'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      email: map['email'] as String? ?? '',
      passwordHash: '',
      storeName: map['storeName'] as String? ?? '',
      recoveryChannel: map['recoveryChannel'] as String? ?? 'sms',
      role: map['role'] as String? ?? 'OWNER',
      ownerId: (map['ownerId'] as num?)?.toInt(),
      createdAt: map['createdAt'] as String? ?? '',
    );
  }

  /// Danh sách tài khoản Người bán / Nhân viên dùng chung cửa hàng (Chủ hộ)
  Future<List<UserModel>> getStaffList() async {
    final response = await apiClient.get('/auth/staff');
    if (response is Map<String, dynamic> && response['staff'] is List) {
      final list = response['staff'] as List;
      return list.map((item) {
        final m = item as Map<String, dynamic>;
        return UserModel(
          id: (m['id'] as num?)?.toInt() ?? 0,
          fullName: m['fullName'] as String? ?? '',
          phone: m['phone'] as String? ?? '',
          email: m['email'] as String? ?? '',
          passwordHash: '',
          storeName: '',
          role: m['role'] as String? ?? 'STAFF',
          createdAt: m['createdAt'] as String? ?? '',
        );
      }).toList();
    }
    return [];
  }

  /// Chủ hộ tạo tài khoản Người bán (STAFF) dùng chung kho & sổ nợ
  Future<UserModel> createStaff({
    required String fullName,
    required String phone,
    required String password,
  }) async {
    final response = await apiClient.post(
      '/auth/staff',
      body: {
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'password': password,
      },
    );
    final map = response as Map<String, dynamic>;
    final m = (map['staff'] as Map<String, dynamic>?) ?? map;
    return UserModel(
      id: (m['id'] as num?)?.toInt() ?? 0,
      fullName: m['fullName'] as String? ?? fullName,
      phone: m['phone'] as String? ?? phone,
      email: m['email'] as String? ?? '',
      passwordHash: '',
      storeName: '',
      role: m['role'] as String? ?? 'STAFF',
      ownerId: (m['ownerId'] as num?)?.toInt(),
      createdAt: m['createdAt'] as String? ?? '',
    );
  }

  /// Chủ hộ thu hồi quyền truy cập của 1 tài khoản Người bán
  Future<void> deleteStaff(int staffId) async {
    await apiClient.delete('/auth/staff/$staffId');
  }

  /// Yêu cầu gửi OTP khôi phục mật khẩu (SMS / Gmail / WhatsApp / Facebook)
  Future<Map<String, dynamic>> sendRecoveryOtp({
    required String identifier,
    required String channel,
  }) async {
    final response = await apiClient.post(
      ApiConstants.sendRecoveryOtp,
      body: {
        'identifier': identifier.trim(),
        'channel': channel.toLowerCase(),
      },
    );

    final map = response as Map<String, dynamic>;
    return {
      'success': map['success'] as bool? ?? true,
      'channel': map['channel'] as String? ?? channel,
      'target': map['target'] as String? ?? identifier,
      'message': map['message'] as String? ?? '',
      'simulatedOtp': map['simulatedOtp'] as String? ?? '',
    };
  }

  /// Xác thực mã OTP 6 số
  Future<Map<String, dynamic>> verifyRecoveryOtp({
    required String identifier,
    required String code,
  }) async {
    final response = await apiClient.post(
      ApiConstants.verifyRecoveryOtp,
      body: {
        'identifier': identifier.trim(),
        'code': code.trim(),
      },
    );

    final map = response as Map<String, dynamic>;
    return {
      'success': map['success'] as bool? ?? true,
      'message': map['message'] as String? ?? '',
    };
  }

  /// Đặt lại mật khẩu mới
  Future<Map<String, dynamic>> resetPassword({
    required String identifier,
    required String code,
    required String newPassword,
  }) async {
    final response = await apiClient.post(
      ApiConstants.resetPassword,
      body: {
        'identifier': identifier.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );

    final map = response as Map<String, dynamic>;
    return {
      'success': map['success'] as bool? ?? true,
      'message': map['message'] as String? ?? 'Đổi mật khẩu thành công',
    };
  }
}
