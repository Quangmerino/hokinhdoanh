import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class CurrencyInputFormatter extends TextInputFormatter {
  static final NumberFormat _formatter = NumberFormat.decimalPattern('vi_VN');
  static final RegExp _digitRegex = RegExp(r'[0-9]');
  static final RegExp _nonDigitRegex = RegExp(r'[^0-9]');
  final int maxDigits;

  CurrencyInputFormatter({this.maxDigits = 14});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    String digitsOnly = newValue.text.replaceAll(_nonDigitRegex, '');
    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    if (digitsOnly.length > maxDigits) {
      digitsOnly = digitsOnly.substring(0, maxDigits);
    }

    final number = int.tryParse(digitsOnly);
    if (number == null) return oldValue;

    final formatted = _formatter.format(number);

    // Calculate intelligent cursor position based on digit count before cursor
    int digitsBeforeCursor = 0;
    final cursorOffset = newValue.selection.baseOffset.clamp(0, newValue.text.length);
    for (int i = 0; i < cursorOffset; i++) {
      if (_digitRegex.hasMatch(newValue.text[i])) {
        digitsBeforeCursor++;
      }
    }

    int newCursorPos = formatted.length;
    int digitCount = 0;
    for (int i = 0; i < formatted.length; i++) {
      if (_digitRegex.hasMatch(formatted[i])) {
        digitCount++;
      }
      if (digitCount == digitsBeforeCursor) {
        newCursorPos = i + 1;
        break;
      }
    }
    if (digitsBeforeCursor == 0) newCursorPos = 0;

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newCursorPos.clamp(0, formatted.length)),
    );
  }

  static String format(num value) {
    return _formatter.format(value.round());
  }

  static int parse(String? text) {
    if (text == null || text.trim().isEmpty) return 0;
    final trimmed = text.trim();
    final isNegative = trimmed.startsWith('-');
    final clean = trimmed.replaceAll(_nonDigitRegex, '');
    final parsed = int.tryParse(clean) ?? 0;
    return isNegative ? -parsed : parsed;
  }
}

class AppFormatters {
  static final NumberFormat _vndFormat = NumberFormat.decimalPattern('vi_VN');

  /// Định dạng tiền kèm ký hiệu đ: 2.000.000đ
  static String formatVnd(num amount) {
    return '${_vndFormat.format(amount.round())}đ';
  }

  /// Chuyển chuỗi định dạng (ví dụ '2.000.000' hoặc '2.000.000đ') về số nguyên
  static int parseVnd(String? text) {
    return CurrencyInputFormatter.parse(text);
  }

  /// Định dạng gọn: 2.5 tr, 500 k
  static String formatCompact(num amount) {
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (abs >= 1000000000) {
      return '$sign${(abs / 1000000000).toStringAsFixed(1)} tỷ';
    } else if (abs >= 1000000) {
      return '$sign${(abs / 1000000).toStringAsFixed(1)} tr';
    } else if (abs >= 1000) {
      return '$sign${(abs / 1000).toStringAsFixed(0)} k';
    }
    return '$sign${abs.round()}đ';
  }

  static String todayIsoDate() => toIsoDate(DateTime.now());

  static String toIsoDate(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static String currentTimeHm() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  static const Map<String, String> _diacritics = {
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
  };

  /// Bỏ dấu tiếng Việt (giữ nguyên hoa/thường cho ký tự Latin).
  static String stripDiacritics(String input) {
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final lower = ch.toLowerCase();
      final mapped = _diacritics[lower];
      if (mapped == null) {
        buf.write(ch);
      } else {
        buf.write(ch == lower ? mapped : mapped.toUpperCase());
      }
    }
    return buf.toString();
  }

  /// Chuẩn hóa chuỗi tìm kiếm: chữ thường, không dấu, gọn khoảng trắng.
  static String normalizeSearch(String input) =>
      stripDiacritics(input).toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Tìm kiếm không phân biệt dấu: "nuoc" khớp "Nước ngọt".
  static bool matchesSearch(String text, String query) {
    final q = normalizeSearch(query);
    if (q.isEmpty) return true;
    return normalizeSearch(text).contains(q);
  }
}
