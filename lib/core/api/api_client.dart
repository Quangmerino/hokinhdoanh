import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import 'api_exception.dart';

class ApiClient {
  final http.Client _client;
  String? _accessToken;
  void Function()? onUnauthorized;

  ApiClient({http.Client? httpClient, this.onUnauthorized})
      : _client = httpClient ?? http.Client();

  String? get accessToken => _accessToken;

  void setAccessToken(String? token) {
    _accessToken = token;
  }

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
      'Accept': 'application/json',
    };
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  Uri _buildUri(String endpoint, [Map<String, dynamic>? queryParams]) {
    final base = ApiConstants.baseUrl;
    final path = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    final urlStr = '$base$path';

    if (queryParams != null && queryParams.isNotEmpty) {
      final sanitizedParams = queryParams.map(
        (key, value) => MapEntry(key, value.toString()),
      );
      return Uri.parse(urlStr).replace(queryParameters: sanitizedParams);
    }
    return Uri.parse(urlStr);
  }

  static const Duration defaultTimeout = Duration(seconds: 45);

  Future<dynamic> _sendRequest(Future<http.Response> Function() requestFn) async {
    try {
      final response = await requestFn().timeout(defaultTimeout);
      return _processResponse(response);
    } on TimeoutException {
      throw const ApiException(
        message: 'Máy chủ phản hồi quá thời gian chờ (Server đang khởi động sau thời gian nghỉ). Vui lòng thử lại.',
        statusCode: 408,
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Không thể kết nối đến máy chủ. Vui lòng kiểm tra kết nối mạng.',
        statusCode: 0,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      final msg = e.toString();
      if (msg.contains('SocketException') || msg.contains('Failed host lookup')) {
        throw const ApiException(
          message: 'Không thể kết nối đến máy chủ. Vui lòng kiểm tra kết nối mạng.',
          statusCode: 0,
        );
      }
      throw ApiException(message: 'Lỗi kết nối: $msg', statusCode: -1);
    }
  }

  Future<dynamic> get(String endpoint, {Map<String, dynamic>? queryParams}) async {
    final uri = _buildUri(endpoint, queryParams);
    return _sendRequest(() => _client.get(uri, headers: _buildHeaders()));
  }

  Future<dynamic> post(String endpoint, {Map<String, dynamic>? body}) async {
    final uri = _buildUri(endpoint);
    return _sendRequest(
      () => _client.post(
        uri,
        headers: _buildHeaders(),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> patch(String endpoint, {Map<String, dynamic>? body}) async {
    final uri = _buildUri(endpoint);
    return _sendRequest(
      () => _client.patch(
        uri,
        headers: _buildHeaders(),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> delete(String endpoint) async {
    final uri = _buildUri(endpoint);
    return _sendRequest(() => _client.delete(uri, headers: _buildHeaders()));
  }

  dynamic _processResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = response.body;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    if (response.statusCode == 401 && _accessToken != null && _accessToken!.isNotEmpty) {
      onUnauthorized?.call();
    }

    String errorMessage = response.statusCode == 429
        ? 'Bạn thao tác quá nhanh. Vui lòng thử lại sau ít phút.'
        : response.statusCode == 403
            ? 'Tài khoản của bạn không có quyền thực hiện thao tác này.'
            : 'Đã có lỗi xảy ra (${response.statusCode})';
    if (decoded is Map<String, dynamic>) {
      final msg = decoded['message'];
      if (msg is String) {
        errorMessage = msg;
      } else if (msg is List) {
        errorMessage = msg.join('\n');
      } else if (decoded['error'] is String) {
        errorMessage = decoded['error'];
      }
    }

    throw ApiException(
      message: errorMessage,
      statusCode: response.statusCode,
    );
  }
}
