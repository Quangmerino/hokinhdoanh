import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Tải trực tiếp file CSV (có UTF-8 BOM chuẩn tiếng Việt Excel) trên trình duyệt Web / PWA
Future<String> saveOrDownloadCsv({
  required String filename,
  required String csvContent,
}) async {
  final bomContent = '\uFEFF$csvContent';
  final bytes = utf8.encode(bomContent);
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8;'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = url;
  anchor.download = filename;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return 'Đã tải xuống file Excel/CSV: $filename';
}
