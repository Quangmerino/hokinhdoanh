import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Mở hộp thoại quét mã vạch (Barcode / QR) bằng Camera (hỗ trợ Web, Android, iOS)
Future<String?> showBarcodeScannerDialog(
  BuildContext context, {
  String title = 'Quét Mã Vạch / QR Sản Phẩm',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _BarcodeScannerDialog(title: title),
  );
}

class _BarcodeScannerDialog extends StatefulWidget {
  final String title;

  const _BarcodeScannerDialog({required this.title});

  @override
  State<_BarcodeScannerDialog> createState() => _BarcodeScannerDialogState();
}

class _BarcodeScannerDialogState extends State<_BarcodeScannerDialog> {
  final MobileScannerController _scannerCtrl = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualCtrl = TextEditingController();
  bool _hasScanned = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _scannerCtrl.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        _hasScanned = true;
        Navigator.pop(context, raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.qr_code_scanner, color: Color(0xFF0F766E)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          IconButton(
            tooltip: 'Bật/Tắt đèn flash',
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off, size: 20),
            onPressed: () {
              _scannerCtrl.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 240,
                width: double.infinity,
                child: MobileScanner(
                  controller: _scannerCtrl,
                  onDetect: _onDetect,
                  errorBuilder: (context, error, child) => Container(
                    color: Colors.black87,
                    padding: const EdgeInsets.all(16),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.videocam_off, color: Colors.orange, size: 36),
                        const SizedBox(height: 8),
                        Text(
                          'Không mở được camera (${error.errorCode.name}).\nHãy cấp quyền Camera hoặc nhập mã thủ công bên dưới.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Đưa mã vạch trên bao bì vào khung hình — hệ thống sẽ tự nhận diện.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hoặc nhập mã thủ công',
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                    ),
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
                    },
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: () {
                    final code = _manualCtrl.text.trim();
                    if (code.isNotEmpty) Navigator.pop(context, code);
                  },
                  child: const Text('Dùng'),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
