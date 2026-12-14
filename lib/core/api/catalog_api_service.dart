import '../models/category_node.dart';
import '../models/supplier_model.dart';
import 'api_client.dart';
import 'api_constants.dart';

class CatalogApiService {
  final ApiClient apiClient;

  CatalogApiService({required this.apiClient});

  // ==================== CATEGORIES ====================

  CategoryNode _mapCategory(Map<String, dynamic> map, {String? name, String? icon}) {
    return CategoryNode(
      id: (map['id'] as num).toInt(),
      parentId: (map['parentId'] as num?)?.toInt(),
      name: map['name'] as String? ?? (name ?? ''),
      icon: map['icon'] as String? ?? (icon ?? '📦'),
      materializedPath: map['materializedPath'] as String? ?? '/',
    );
  }

  Future<List<CategoryNode>> getCategories() async {
    final response = await apiClient.get(ApiConstants.categories);
    if (response is List) {
      return response
          .whereType<Map>()
          .map((m) => _mapCategory(Map<String, dynamic>.from(m)))
          .toList();
    }
    return [];
  }

  Future<CategoryNode> createCategory({
    required String name,
    String icon = '📦',
    int? parentId,
  }) async {
    final response = await apiClient.post(
      ApiConstants.categories,
      body: {'name': name.trim(), 'icon': icon.trim(), 'parentId': parentId},
    );
    final map = response as Map<String, dynamic>;
    final catMap = (map['category'] as Map<String, dynamic>?) ?? map;
    return _mapCategory(catMap, name: name, icon: icon);
  }

  Future<CategoryNode> updateCategory(
    int id, {
    String? name,
    String? icon,
    int? parentId,
    bool includeParentId = false,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (icon != null) body['icon'] = icon.trim();
    if (includeParentId || parentId != null) body['parentId'] = parentId;

    final response = await apiClient.patch('${ApiConstants.categories}/$id', body: body);
    final map = response as Map<String, dynamic>;
    final catMap = (map['category'] as Map<String, dynamic>?) ?? map;
    return _mapCategory(catMap, name: name, icon: icon);
  }

  Future<void> deleteCategory(int id) async {
    await apiClient.delete('${ApiConstants.categories}/$id');
  }

  // ==================== SUPPLIERS ====================

  Future<List<SupplierModel>> getSuppliers() async {
    final response = await apiClient.get(ApiConstants.suppliers);
    if (response is Map<String, dynamic> && response['suppliers'] is List) {
      return (response['suppliers'] as List)
          .whereType<Map>()
          .map((m) => SupplierModel.fromApi(Map<String, dynamic>.from(m)))
          .toList();
    }
    return [];
  }

  /// Tạo NCC. [payableDebt] chỉ dùng làm nợ đầu kỳ (máy chủ ghi vào sổ cái NCC).
  Future<SupplierModel> createSupplier({
    required String name,
    String phone = '',
    String address = '',
    int payableDebt = 0,
    List<int> categoryIds = const [],
  }) async {
    final response = await apiClient.post(
      ApiConstants.suppliers,
      body: {
        'name': name.trim(),
        'phone': phone.trim().isEmpty ? null : phone.trim(),
        'address': address.trim().isEmpty ? null : address.trim(),
        'payableDebt': payableDebt,
        'categoryIds': categoryIds,
      },
    );
    final map = response as Map<String, dynamic>;
    return SupplierModel.fromApi((map['supplier'] as Map<String, dynamic>?) ?? map);
  }

  /// Cập nhật thông tin NCC. Công nợ chỉ thay đổi qua nhập hàng / trả nợ.
  Future<SupplierModel> updateSupplier(
    int id, {
    String? name,
    String? phone,
    String? address,
    List<int>? categoryIds,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (phone != null) body['phone'] = phone.trim();
    if (address != null) body['address'] = address.trim();
    if (categoryIds != null) body['categoryIds'] = categoryIds;

    final response = await apiClient.patch('${ApiConstants.suppliers}/$id', body: body);
    final map = response as Map<String, dynamic>;
    return SupplierModel.fromApi((map['supplier'] as Map<String, dynamic>?) ?? map);
  }

  Future<Map<String, dynamic>> paySupplierDebt(
    int id, {
    required int amount,
    String? note,
    String paymentMethod = 'CASH',
  }) async {
    final response = await apiClient.post(
      '${ApiConstants.suppliers}/$id/pay-debt',
      body: {'amount': amount, 'note': note, 'paymentMethod': paymentMethod},
    );
    return response as Map<String, dynamic>;
  }

  /// Sổ cái công nợ NCC (mới nhất trước)
  Future<List<SupplierLedgerEntry>> getSupplierLedger(int id) async {
    final response = await apiClient.get('${ApiConstants.suppliers}/$id/ledger');
    if (response is Map<String, dynamic> && response['ledger'] is List) {
      return (response['ledger'] as List)
          .whereType<Map>()
          .map((m) => SupplierLedgerEntry.fromApi(Map<String, dynamic>.from(m)))
          .toList();
    }
    return [];
  }

  Future<void> deleteSupplier(int id) async {
    await apiClient.delete('${ApiConstants.suppliers}/$id');
  }
}
