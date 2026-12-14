import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<String> savePngBytesImpl(Uint8List bytes, String fileName) async {
  final safeName = fileName.endsWith('.png') ? fileName : '$fileName.png';
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = safeName
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return 'Đã tải ảnh mã VietQR ($safeName)!';
}

Future<String> printThermalReceiptImpl({
  required String title,
  required String bodyText,
}) async {
  final escapedTitle = title
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  final escapedBody = bodyText
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  final html = '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<title>$escapedTitle</title>
<style>
  @page { size: 58mm auto; margin: 2mm; }
  body { font-family: monospace; font-size: 12px; width: 54mm; margin: 0 auto; color: #000; }
  pre { white-space: pre-wrap; word-wrap: break-word; font-family: monospace; margin: 0; line-height: 1.4; }
</style>
</head>
<body onload="window.print(); setTimeout(() => window.close(), 400);">
<pre>$escapedBody</pre>
</body>
</html>
''';
  final blob = web.Blob(
    [html.toJS].toJS,
    web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank');
  return 'Đã mở cửa sổ in hóa đơn nhiệt 58mm!';
}
