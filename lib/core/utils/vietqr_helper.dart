import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme/app_theme.dart';
import 'formatters.dart';
import 'qr_downloader.dart';

/// Chuẩn tạo chuỗi VietQR EMVCo (NAPAS 247) nội bộ + Link chia sẻ Zalo.
/// Hoạt động 100% offline, không lỗi CORS trên Web, không phụ thuộc server ảnh ngoài.
abstract final class VietQrHelper {
  static const Map<String, ({String bin, String shortCode, String displayName})>
      _banks = {
    'mb': (bin: '970422', shortCode: 'MB', displayName: 'MB Bank'),
    'mbbank': (bin: '970422', shortCode: 'MB', displayName: 'MB Bank'),
    'vietcombank': (bin: '970436', shortCode: 'VCB', displayName: 'Vietcombank'),
    'vcb': (bin: '970436', shortCode: 'VCB', displayName: 'Vietcombank'),
    'techcombank': (bin: '970407', shortCode: 'TCB', displayName: 'Techcombank'),
    'tcb': (bin: '970407', shortCode: 'TCB', displayName: 'Techcombank'),
    'bidv': (bin: '970418', shortCode: 'BIDV', displayName: 'BIDV'),
    'vietinbank': (bin: '970415', shortCode: 'ICB', displayName: 'VietinBank'),
    'icb': (bin: '970415', shortCode: 'ICB', displayName: 'VietinBank'),
    'acb': (bin: '970416', shortCode: 'ACB', displayName: 'ACB'),
    'vpbank': (bin: '970432', shortCode: 'VPB', displayName: 'VPBank'),
    'vpb': (bin: '970432', shortCode: 'VPB', displayName: 'VPBank'),
    'tpbank': (bin: '970423', shortCode: 'TPB', displayName: 'TPBank'),
    'tpb': (bin: '970423', shortCode: 'TPB', displayName: 'TPBank'),
    'agribank': (bin: '970405', shortCode: 'VBA', displayName: 'Agribank'),
    'vba': (bin: '970405', shortCode: 'VBA', displayName: 'Agribank'),
    'vib': (bin: '970441', shortCode: 'VIB', displayName: 'VIB'),
    'sacombank': (bin: '970403', shortCode: 'STB', displayName: 'Sacombank'),
    'stb': (bin: '970403', shortCode: 'STB', displayName: 'Sacombank'),
    'hdbank': (bin: '970437', shortCode: 'HDB', displayName: 'HDBank'),
    'hdb': (bin: '970437', shortCode: 'HDB', displayName: 'HDBank'),
    'msb': (bin: '970426', shortCode: 'MSB', displayName: 'MSB'),
    'ocb': (bin: '970448', shortCode: 'OCB', displayName: 'OCB'),
    'shb': (bin: '970443', shortCode: 'SHB', displayName: 'SHB'),
    'eximbank': (bin: '970431', shortCode: 'EIB', displayName: 'Eximbank'),
    'lpbank': (bin: '970449', shortCode: 'LPB', displayName: 'LPBank'),
    'lienviet': (bin: '970449', shortCode: 'LPB', displayName: 'LPBank'),
    'seabank': (bin: '970440', shortCode: 'SEAB', displayName: 'SeABank'),
    'namabank': (bin: '970428', shortCode: 'NAB', displayName: 'Nam A Bank'),
    'scb': (bin: '970429', shortCode: 'SCB', displayName: 'SCB'),
    'abbank': (bin: '970425', shortCode: 'ABB', displayName: 'ABBank'),
    'bacabank': (bin: '970409', shortCode: 'BAB', displayName: 'Bac A Bank'),
    'vietbank': (bin: '970433', shortCode: 'VIETBANK', displayName: 'VietBank'),
    'vietabank': (bin: '970427', shortCode: 'VAB', displayName: 'VietABank'),
    'kienlong': (bin: '970452', shortCode: 'KLB', displayName: 'KienlongBank'),
    'shinhan': (bin: '970424', shortCode: 'SHBVN', displayName: 'Shinhan Bank'),
    'cake': (bin: '546034', shortCode: 'CAKE', displayName: 'CAKE by VPBank'),
    'timo': (bin: '963388', shortCode: 'TIMO', displayName: 'Timo'),
  };

  static ({String bin, String shortCode, String displayName})? resolveBank(
    String bankName,
  ) {
    final normalized = stripDiacritics(bankName)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (normalized.isEmpty) return null;

    // Nếu người dùng nhập thẳng mã BIN 6 số
    if (RegExp(r'^\d{6}$').hasMatch(normalized)) {
      return (bin: normalized, shortCode: normalized, displayName: bankName.trim());
    }

    if (_banks.containsKey(normalized)) {
      return _banks[normalized];
    }
    for (final entry in _banks.entries) {
      if (normalized.contains(entry.key)) {
        return entry.value;
      }
    }
    return null;
  }

  static String cleanAccountNumber(String raw) {
    return raw.trim().replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
  }

  /// Loại bỏ dấu tiếng Việt để tương thích 100% chuẩn NAPAS 247 & URL.
  static String stripDiacritics(String input) {
    const map = {
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
      'À': 'A', 'Á': 'A', 'Ạ': 'A', 'Ả': 'A', 'Ã': 'A',
      'Â': 'A', 'Ầ': 'A', 'Ấ': 'A', 'Ậ': 'A', 'Ẩ': 'A', 'Ẫ': 'A',
      'Ă': 'A', 'Ằ': 'A', 'Ắ': 'A', 'Ặ': 'A', 'Ẳ': 'A', 'Ẵ': 'A',
      'È': 'E', 'É': 'E', 'Ẹ': 'E', 'Ẻ': 'E', 'Ẽ': 'E',
      'Ê': 'E', 'Ề': 'E', 'Ế': 'E', 'Ệ': 'E', 'Ể': 'E', 'Ễ': 'E',
      'Ì': 'I', 'Í': 'I', 'Ị': 'I', 'Ỉ': 'I', 'Ĩ': 'I',
      'Ò': 'O', 'Ó': 'O', 'Ọ': 'O', 'Ỏ': 'O', 'Õ': 'O',
      'Ô': 'O', 'Ồ': 'O', 'Ố': 'O', 'Ộ': 'O', 'Ổ': 'O', 'Ỗ': 'O',
      'Ơ': 'O', 'Ờ': 'O', 'Ớ': 'O', 'Ợ': 'O', 'Ở': 'O', 'Ỡ': 'O',
      'Ù': 'U', 'Ú': 'U', 'Ụ': 'U', 'Ủ': 'U', 'Ũ': 'U',
      'Ư': 'U', 'Ừ': 'U', 'Ứ': 'U', 'Ự': 'U', 'Ử': 'U', 'Ữ': 'U',
      'Ỳ': 'Y', 'Ý': 'Y', 'Ỵ': 'Y', 'Ỷ': 'Y', 'Ỹ': 'Y',
      'Đ': 'D',
    };
    final buf = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      buf.write(map[ch] ?? ch);
    }
    return buf.toString();
  }

  static String sanitizeDescription(String raw, {int maxLength = 50}) {
    final ascii = stripDiacritics(raw)
        .replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (ascii.length <= maxLength) return ascii;
    return ascii.substring(0, maxLength).trim();
  }

  static String _tlv(String tag, String value) {
    final len = value.length.toString().padLeft(2, '0');
    return '$tag$len$value';
  }

  /// CRC-16/CCITT-FALSE (polynomial 0x1021, initial value 0xFFFF) theo chuẩn EMVCo.
  static String crc16Ccitt(String input) {
    var crc = 0xFFFF;
    for (var i = 0; i < input.length; i++) {
      crc ^= (input.codeUnitAt(i) & 0xFF) << 8;
      for (var bit = 0; bit < 8; bit++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  /// Tạo chuỗi EMVCo VietQR chuẩn NAPAS 247 để render QR trực tiếp.
  static String? buildEmvCoPayload({
    required String bankName,
    required String accountNumber,
    int amount = 0,
    String addInfo = '',
  }) {
    final bank = resolveBank(bankName);
    final acc = cleanAccountNumber(accountNumber);
    if (bank == null || acc.isEmpty) return null;

    final beneficiary = _tlv('00', bank.bin) + _tlv('01', acc);
    final merchantInfo = _tlv('00', 'A000000727') +
        _tlv('01', beneficiary) +
        _tlv('02', 'QRIBFTTA');

    final cleanInfo = sanitizeDescription(addInfo);
    final buffer = StringBuffer()
      ..write(_tlv('00', '01')) // Payload Format Indicator
      ..write(_tlv('01', amount > 0 ? '12' : '11')) // 12=Dynamic, 11=Static
      ..write(_tlv('38', merchantInfo)) // VietQR NAPAS 247
      ..write(_tlv('53', '704')); // VND

    if (amount > 0) {
      buffer.write(_tlv('54', amount.toString()));
    }

    buffer.write(_tlv('58', 'VN'));

    if (cleanInfo.isNotEmpty) {
      buffer.write(_tlv('62', _tlv('08', cleanInfo)));
    }

    final payloadWithoutCrc = '${buffer}6304';
    final crc = crc16Ccitt(payloadWithoutCrc);
    return '$payloadWithoutCrc$crc';
  }

  /// Tạo link img.vietqr.io đúng chuẩn (dùng BIN 6 số, %20 cho dấu cách, không dấu) để gửi Zalo.
  static String? buildQuickLinkUrl({
    required String bankName,
    required String accountNumber,
    int amount = 0,
    String addInfo = '',
    String accountName = '',
  }) {
    final bank = resolveBank(bankName);
    final acc = cleanAccountNumber(accountNumber);
    if (bank == null || acc.isEmpty) return null;

    final queryParts = <String>[];
    if (amount > 0) {
      queryParts.add('amount=$amount');
    }
    final cleanInfo = sanitizeDescription(addInfo);
    if (cleanInfo.isNotEmpty) {
      queryParts.add('addInfo=${Uri.encodeComponent(cleanInfo)}');
    }
    final cleanHolder = sanitizeDescription(accountName, maxLength: 50).toUpperCase();
    if (cleanHolder.isNotEmpty) {
      queryParts.add('accountName=${Uri.encodeComponent(cleanHolder)}');
    }
    final query = queryParts.isEmpty ? '' : '?${queryParts.join('&')}';
    return 'https://img.vietqr.io/image/${bank.bin}-$acc-compact2.png$query';
  }
}

/// Thẻ hiển thị mã VietQR chuẩn NAPAS 247 render nội bộ sắc nét, có nút tải ảnh PNG.
class VietQrCard extends StatefulWidget {
  final String payload;
  final String bankName;
  final String accountNumber;
  final String accountHolder;
  final int amount;
  final String addInfo;
  final double qrSize;
  final bool showDownloadButton;

  const VietQrCard({
    super.key,
    required this.payload,
    required this.bankName,
    required this.accountNumber,
    required this.accountHolder,
    required this.amount,
    required this.addInfo,
    this.qrSize = 200,
    this.showDownloadButton = true,
  });

  @override
  State<VietQrCard> createState() => _VietQrCardState();
}

class _VietQrCardState extends State<VietQrCard> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _saving = false;

  Future<void> _downloadPng() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();
      final msg = await QrAndReceiptExporter.savePngBytes(
        bytes,
        'vietqr_${widget.accountNumber}_${widget.amount}.png',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: _boundaryKey,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: semantic.cardBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'VietQR · NAPAS 247',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                QrImageView(
                  data: widget.payload,
                  version: QrVersions.auto,
                  size: widget.qrSize,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
                const SizedBox(height: 10),
                if (widget.amount > 0) ...[
                  Text(
                    AppFormatters.formatVnd(widget.amount),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  '${widget.bankName} · ${widget.accountNumber}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                if (widget.accountHolder.trim().isNotEmpty)
                  Text(
                    widget.accountHolder.trim().toUpperCase(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                if (widget.addInfo.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'ND: ${VietQrHelper.sanitizeDescription(widget.addInfo)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (widget.showDownloadButton) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
            ),
            onPressed: _saving ? null : _downloadPng,
            icon: _saving
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded, size: 17),
            label: Text(_saving ? 'Đang tạo ảnh PNG…' : 'Tải ảnh mã QR (PNG)'),
          ),
        ],
      ],
    );
  }
}
