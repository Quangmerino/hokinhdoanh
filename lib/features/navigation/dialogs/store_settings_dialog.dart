import 'package:flutter/material.dart';
import '../../../core/api/api_constants.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/validators.dart';

void showStoreSettingsDialog(BuildContext context, BusinessController ctrl) {
  showDialog(
    context: context,
    builder: (_) => _StoreSettingsDialog(ctrl: ctrl),
  );
}

class _StoreSettingsDialog extends StatefulWidget {
  final BusinessController ctrl;

  const _StoreSettingsDialog({required this.ctrl});

  @override
  State<_StoreSettingsDialog> createState() => _StoreSettingsDialogState();
}

class _StoreSettingsDialogState extends State<_StoreSettingsDialog> {
  static const _commonBanks = [
    'MB Bank',
    'Vietcombank',
    'Techcombank',
    'BIDV',
    'VietinBank',
    'ACB',
    'VPBank',
    'TPBank',
    'Agribank',
    'VIB',
    'Sacombank',
    'HDBank',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _subCtrl;
  late final TextEditingController _accCtrl;
  late final TextEditingController _holderCtrl;
  late String _selectedBank;
  late String _selectedTheme;
  late double _selectedFontScale;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final cfg = widget.ctrl.storeConfig;
    _nameCtrl = TextEditingController(text: cfg.storeName);
    _subCtrl = TextEditingController(text: cfg.storeSubtitle);
    _accCtrl = TextEditingController(text: cfg.bankAccount);
    _holderCtrl = TextEditingController(text: cfg.bankHolder);
    _selectedBank = _commonBanks.contains(cfg.bankName) ? cfg.bankName : _commonBanks.first;
    _selectedTheme = cfg.themeMode;
    _selectedFontScale = widget.ctrl.fontScale;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subCtrl.dispose();
    _accCtrl.dispose();
    _holderCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final err = await widget.ctrl.updateStoreConfig(StoreConfig(
      storeName: _nameCtrl.text.trim().isEmpty ? 'HỘ KINH DOANH CỦA TÔI' : _nameCtrl.text.trim(),
      storeSubtitle: _subCtrl.text.trim(),
      bankName: _selectedBank,
      bankAccount: _accCtrl.text.trim(),
      bankHolder: _holderCtrl.text.trim().toUpperCase(),
      themeMode: _selectedTheme,
    ));

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi cập nhật cài đặt: $err'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã cập nhật thông tin cửa hàng & VietQR!'),
        backgroundColor: Color(0xFF0F766E),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: isDark ? Colors.teal.shade900 : const Color(0xFFE0F2F1),
            child: Icon(Icons.storefront, color: isDark ? Colors.tealAccent : const Color(0xFF0F766E)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Cài Đặt Cửa Hàng & VietQR',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên Cửa Hàng / Hộ Kinh Doanh *',
                    hintText: 'VD: Cửa Hàng Tạp Hóa Minh Quang',
                    prefixIcon: Icon(Icons.store),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  validator: (v) => Validators.required(v, 'Tên cửa hàng không được để trống'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _subCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả / Ngành nghề kinh doanh',
                    hintText: 'VD: Tạp hóa tổng hợp • Bán buôn & bán lẻ',
                    prefixIcon: Icon(Icons.subtitles_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '🏦 Thông Tin Tài Khoản Nhận Chuyển Khoản (VietQR)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedBank,
                  decoration: const InputDecoration(
                    labelText: 'Tên Ngân hàng',
                    prefixIcon: Icon(Icons.account_balance),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  items: _commonBanks.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedBank = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _accCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số tài khoản ngân hàng',
                    hintText: 'VD: 0987654321',
                    prefixIcon: Icon(Icons.credit_card),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _holderCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Tên Chủ tài khoản (viết hoa không dấu)',
                    hintText: 'VD: NGUYEN VAN A',
                    prefixIcon: Icon(Icons.person_pin_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '🌓 Giao Diện Ứng Dụng (Theme)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: 'system',
                      label: Text('Hệ thống', style: TextStyle(fontSize: 11)),
                      icon: Icon(Icons.brightness_auto, size: 16),
                    ),
                    ButtonSegment(
                      value: 'light',
                      label: Text('Sáng', style: TextStyle(fontSize: 11)),
                      icon: Icon(Icons.light_mode, size: 16),
                    ),
                    ButtonSegment(
                      value: 'dark',
                      label: Text('Tối', style: TextStyle(fontSize: 11)),
                      icon: Icon(Icons.dark_mode, size: 16),
                    ),
                  ],
                  selected: {_selectedTheme},
                  onSelectionChanged: (v) => setState(() => _selectedTheme = v.first),
                ),
                const SizedBox(height: 16),
                const Text(
                  '🔤 Cỡ Chữ Dễ Đọc (Hỗ trợ người lớn tuổi)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<double>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 1.0, label: Text('Thường', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: 1.15, label: Text('Lớn', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                      ButtonSegment(value: 1.30, label: Text('Rất lớn', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold))),
                    ],
                    selected: {_selectedFontScale},
                    onSelectionChanged: (v) {
                      setState(() => _selectedFontScale = v.first);
                      widget.ctrl.setFontScale(v.first);
                    },
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '🌐 Môi Trường Máy Chủ (Backend API)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.teal.shade900.withValues(alpha: 0.35) : const Color(0xFFE0F2F1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (isDark ? Colors.tealAccent : const Color(0xFF0F766E)).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.cloud_done, size: 18, color: isDark ? Colors.tealAccent : const Color(0xFF0F766E)),
                          const SizedBox(width: 8),
                          Text(
                            'LIVE PRODUCTION (Render Cloud)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: isDark ? Colors.tealAccent : const Color(0xFF0F766E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ApiConstants.baseUrl,
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: isDark ? Colors.white70 : const Color(0xFF134E4A),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton.icon(
          icon: _isSaving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.check, size: 18),
          onPressed: _isSaving ? null : _handleSave,
          label: Text(_isSaving ? 'Đang lưu...' : 'Lưu Cài Đặt'),
        ),
      ],
    );
  }
}
