import 'package:flutter/services.dart';

/// Dự phòng trên Mobile/Desktop: sao chép CSV vào Clipboard để dán vào Excel / Google Sheets
Future<String> saveOrDownloadCsv({
  required String filename,
  required String csvContent,
}) async {
  await Clipboard.setData(ClipboardData(text: csvContent));
  return 'Đã sao chép dữ liệu báo cáo ($filename) vào bộ nhớ tạm — bạn có thể dán trực tiếp vào Excel hoặc Google Sheets!';
}
