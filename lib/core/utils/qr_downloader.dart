import 'dart:typed_data';

import 'qr_downloader_stub.dart'
    if (dart.library.js_interop) 'qr_downloader_web.dart';

/// Lưu ảnh PNG (mã VietQR) đa nền tảng & In hóa đơn nhiệt 58mm trên Web.
abstract final class QrAndReceiptExporter {
  static Future<String> savePngBytes(Uint8List bytes, String fileName) {
    return savePngBytesImpl(bytes, fileName);
  }

  static Future<String> printThermalReceipt({
    required String title,
    required String bodyText,
  }) {
    return printThermalReceiptImpl(title: title, bodyText: bodyText);
  }
}
