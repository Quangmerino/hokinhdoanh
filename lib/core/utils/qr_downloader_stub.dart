import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> savePngBytesImpl(Uint8List bytes, String fileName) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final safeName = fileName.endsWith('.png') ? fileName : '$fileName.png';
    final file = File(p.join(dir.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    return 'Đã lưu ảnh mã QR tại: ${file.path}';
  } catch (e) {
    return 'Không thể lưu ảnh QR: $e';
  }
}

Future<String> printThermalReceiptImpl({
  required String title,
  required String bodyText,
}) async {
  await Clipboard.setData(ClipboardData(text: bodyText));
  return 'Đã sao chép mẫu hóa đơn nhiệt 58mm vào bộ nhớ tạm (sẵn sàng dán vào app in Bluetooth)!';
}
