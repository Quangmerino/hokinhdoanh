import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/services/pwa_install.dart';
import '../../core/utils/formatters.dart';

const String _appLiveUrl = 'https://quangmerino.github.io/hokinhdoanh/';

void showSupportAndGuideSheet(
  BuildContext context,
  BusinessController ctrl, {
  int initialTab = 0, // 0 = Hướng dẫn, 1 = Hỗ trợ / Báo lỗi, 2 = Cài App PWA
  void Function(int navIndex)? onNavigateTab,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _SupportAndGuideSheet(
      ctrl: ctrl,
      initialTab: initialTab,
      onNavigateTab: onNavigateTab,
    ),
  );
}

class _SupportAndGuideSheet extends StatefulWidget {
  final BusinessController ctrl;
  final int initialTab;
  final void Function(int navIndex)? onNavigateTab;

  const _SupportAndGuideSheet({
    required this.ctrl,
    required this.initialTab,
    this.onNavigateTab,
  });

  @override
  State<_SupportAndGuideSheet> createState() => _SupportAndGuideSheetState();
}

class _SupportAndGuideSheetState extends State<_SupportAndGuideSheet> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();

  late int _activeTab;
  String _requestType = 'FEATURE'; // 'BUG', 'FEATURE', 'HELP'
  String _module = 'Bán / Nhập hàng (POS)';
  String? _generatedTicket;
  late final VoidCallback _stopListeningForInstall;
  String? _installMessage;

  static const _modules = [
    'Danh mục & Mặt hàng',
    'Bán / Nhập hàng (POS)',
    'Kho & Giá thị trường',
    'Sổ nợ Hộ GĐ & VietQR',
    'Báo cáo Dòng tiền',
    'Đăng nhập / Tài khoản',
    'Khác',
  ];

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _stopListeningForInstall = listenForPwaInstallChanges(() {
      if (mounted) setState(() {});
    });
    final userPhone = widget.ctrl.currentUser?.phone ?? '';
    if (userPhone.isNotEmpty) {
      _contactCtrl.text = userPhone;
    }
  }

  @override
  void dispose() {
    _stopListeningForInstall();
    _descCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'BUG':
        return '🐛 Báo lỗi ứng dụng';
      case 'HELP':
        return '❓ Cần hướng dẫn sử dụng';
      case 'FEATURE':
      default:
        return '✨ Yêu cầu cập nhật tính năng';
    }
  }

  void _submitSupportTicket() {
    if (!_formKey.currentState!.validate()) return;
    final user = widget.ctrl.currentUser;
    final store = widget.ctrl.storeConfig.storeName;
    final platform = kIsWeb ? 'Web / PWA' : 'Mobile App';
    final nowStr = '${AppFormatters.todayIsoDate()} ${AppFormatters.currentTimeHm()}';

    final ticket = [
      '=== YÊU CẦU HỖ TRỢ - SỔ TAY HỘ KINH DOANH ===',
      '• Loại yêu cầu: ${_typeLabel(_requestType)}',
      '• Mục liên quan: $_module',
      '• Cửa hàng: $store',
      if (user != null) '• Người gửi: ${user.fullName} (${user.phone})',
      if (_contactCtrl.text.trim().isNotEmpty) '• Liên hệ: ${_contactCtrl.text.trim()}',
      '• Nền tảng: $platform • Thời gian: $nowStr',
      '• Nội dung chi tiết:',
      _descCtrl.text.trim(),
      '=============================================',
    ].join('\n');

    Clipboard.setData(ClipboardData(text: ticket));
    setState(() => _generatedTicket = ticket);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ Đã tạo & sao chép phiếu hỗ trợ! Bạn chỉ cần dán (Paste) gửi qua Zalo cho quản trị viên.'),
        backgroundColor: Color(0xFF0F766E),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollController) => Column(
        children: [
          // Drag handle + Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: isDark ? Colors.teal.shade900 : const Color(0xFFE0F2F1),
                      child: Icon(
                        Icons.support_agent,
                        color: isDark ? Colors.tealAccent : const Color(0xFF0F766E),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hướng Dẫn & Hỗ Trợ Người Dùng',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),

                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      textStyle: WidgetStateProperty.all(
                        const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    segments: const [
                      ButtonSegment(value: 0, icon: Icon(Icons.menu_book_outlined, size: 15), label: Text('Hướng dẫn')),
                      ButtonSegment(value: 1, icon: Icon(Icons.bug_report_outlined, size: 15), label: Text('Hỗ trợ')),
                      ButtonSegment(value: 2, icon: Icon(Icons.install_mobile, size: 15), label: Text('Cài app')),
                    ],
                    selected: {_activeTab},
                    onSelectionChanged: (v) => setState(() => _activeTab = v.first),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Tab Body
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              children: [
                if (_activeTab == 0) _buildUserGuideTab(isDark),
                if (_activeTab == 1) _buildSupportRequestTab(isDark),
                if (_activeTab == 2) _buildPwaInstallTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: HƯỚNG DẪN SỬ DỤNG ====================
  Widget _buildUserGuideTab(bool isDark) {
    final steps = [
      (
        'Bước 1: Tạo Danh mục, Nhà cung cấp & Mặt hàng',
        'Vào tab "Danh mục" → bấm "+ Danh mục" (VD: Bia nước ngọt, Gạo), sau đó thêm "+ Nhà cung cấp" và "+ Mặt hàng".\n'
            '💡 Mẹo hay: Nếu bán cả sỉ lẫn lẻ (VD: 1 Thùng = 24 Lon hoặc 1 Thùng = 4 Lốc), bật mục "Bán theo đơn vị thứ 2" để phần mềm tự động trừ kho chính xác.',
        Icons.account_tree_outlined,
        Colors.teal,
        0,
      ),
      (
        'Bước 2: Bán hàng & Nhập kho cực nhanh trên POS',
        'Vào tab "Bán / Nhập":\n'
            '• Gõ tìm nhanh tên hàng hoặc lọc theo danh mục để bấm thêm vào giỏ.\n'
            '• Bấm trực tiếp vào số lượng hoặc giá tiền trên giỏ để sửa số lẻ (VD: 0.5 Kg) hoặc đổi giá bán.\n'
            '• Khách quen mua chịu: chọn tên Hộ Gia Đình → nhập số tiền trả trước (hoặc bấm "Ghi nợ 100%") → bấm "HOÀN TẤT & LƯU SỔ NGAY".',
        Icons.point_of_sale,
        Colors.indigo,
        1,
      ),
      (
        'Bước 3: Theo dõi Kho trực quan (< 10) & Giá thị trường',
        'Vào tab "Kho & Giá TT":\n'
            '• Mặt hàng nào tồn dưới 10 sẽ tự động báo đỏ trên Chuông thông báo & thanh điều hướng.\n'
            '• Dùng nút "+ Nhập nhanh", "- Hao hụt", "Kiểm kê" để chỉnh kho trong 3 giây.\n'
            '• Sang mục "Giá Thị Trường" và cấp quyền vị trí GPS để xem bản tin giá hàng ngày từ Bộ Công Thương & Sở Công Thương tỉnh của bạn.',
        Icons.inventory_2_outlined,
        Colors.orange.shade800,
        2,
      ),
      (
        'Bước 4: Sổ nợ Hộ Gia Đình & Nhắc nợ VietQR qua Zalo',
        'Vào tab "Sổ nợ":\n'
            '• Xem rõ từng hộ đang nợ bao nhiêu tiền, giữ bao nhiêu vỏ bình/két và toàn bộ lịch sử mua chịu.\n'
            '• Bấm "Thu Nợ / Trả Vỏ" khi khách trả tiền hoặc chỉ mang vỏ bình đến trả.\n'
            '• Bấm "Nhắc nợ VietQR" để sinh mã QR chuyển khoản tự động điền sẵn số tiền nợ và sao chép gửi Zalo.',
        Icons.family_restroom,
        Colors.deepOrange,
        3,
      ),
      (
        'Bước 5: Xem Lãi/Lỗ & Sổ quỹ Dòng tiền',
        'Vào tab "Dòng tiền":\n'
            '• Chọn xem theo Ngày / Tuần / Tháng / Năm và bấm mũi tên < > để xem lại các kỳ trước.\n'
            '• Theo dõi ngay Doanh thu, Giá vốn, Lãi gộp, Chi phí vận hành, Lãi ròng và Tồn quỹ hiện tại.\n'
            '• Bấm "Phiếu Thu" / "Phiếu Chi" để ghi tiền điện, tiền bao bì hoặc trả nợ Nhà cung cấp.',
        Icons.bar_chart_rounded,
        Colors.green.shade700,
        4,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: isDark ? Colors.teal.shade900.withValues(alpha: 0.35) : const Color(0xFFE0F2F1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.teal.withValues(alpha: 0.4)),
          ),
          child: const Row(
            children: [
              Icon(Icons.lightbulb_outline, color: Color(0xFF0F766E)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Mẹo dùng hiệu quả: Hãy vào Cài đặt (⚙️) điền sẵn Tên cửa hàng & Số tài khoản ngân hàng 1 lần duy nhất để mọi phiếu nhắc nợ đều tự tạo mã VietQR chuẩn!',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
        ...steps.map((s) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF152238) : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: s.$4.withValues(alpha: 0.15),
                        child: Icon(s.$3, size: 18, color: s.$4),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(s.$1, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(s.$2, style: const TextStyle(fontSize: 12, height: 1.45)),
                  if (widget.onNavigateTab != null) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onNavigateTab!(s.$5);
                        },
                        icon: const Icon(Icons.arrow_forward, size: 14),
                        label: const Text('Mở mục này ngay', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ],
              ),
            )),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => setState(() => _activeTab = 1),
          icon: const Icon(Icons.support_agent),
          label: const Text('Vẫn còn vướng mắc? Gửi yêu cầu hỗ trợ / báo lỗi'),
        ),
      ],
    );
  }

  // ==================== TAB 2: YÊU CẦU HỖ TRỢ / BÁO LỖI ====================
  Widget _buildSupportRequestTab(bool isDark) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Bạn gặp lỗi hoặc muốn nâng cấp thêm tính năng mới? Hãy điền ngắn gọn bên dưới để tạo phiếu gửi trực tiếp cho kỹ thuật viên:',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),

          const Text('Loại yêu cầu:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('✨ Tính năng mới', style: TextStyle(fontSize: 12)),
                selected: _requestType == 'FEATURE',
                onSelected: (_) => setState(() => _requestType = 'FEATURE'),
              ),
              ChoiceChip(
                label: const Text('🐛 Báo lỗi app', style: TextStyle(fontSize: 12)),
                selected: _requestType == 'BUG',
                onSelected: (_) => setState(() => _requestType = 'BUG'),
              ),
              ChoiceChip(
                label: const Text('❓ Cần hướng dẫn', style: TextStyle(fontSize: 12)),
                selected: _requestType == 'HELP',
                onSelected: (_) => setState(() => _requestType = 'HELP'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            initialValue: _module,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Mục / Màn hình liên quan',
              prefixIcon: Icon(Icons.apps_outlined),
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
            items: _modules.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
            onChanged: (v) {
              if (v != null) setState(() => _module = v);
            },
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _descCtrl,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Mô tả chi tiết lỗi hoặc tính năng mong muốn *',
              hintText: _requestType == 'BUG'
                  ? 'VD: Khi bấm lưu đơn hàng trên màn Bán hàng thì thấy báo...'
                  : 'VD: Tôi muốn thêm chức năng in hóa đơn Bluetooth hoặc xuất file Excel...',
              alignLabelWithHint: true,
              border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
            validator: (v) => (v == null || v.trim().length < 5)
                ? 'Vui lòng mô tả ít nhất 5 ký tự để kỹ thuật hỗ trợ chính xác'
                : null,
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _contactCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'SĐT / Zalo liên hệ lại (tùy chọn)',
              prefixIcon: Icon(Icons.phone_outlined),
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
          ),
          const SizedBox(height: 14),

          SizedBox(
            height: 46,
            child: FilledButton.icon(
              onPressed: _submitSupportTicket,
              icon: const Icon(Icons.send_outlined, size: 18),
              label: const Text('Tạo & Sao Chép Phiếu Hỗ Trợ (Gửi Zalo)', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),

          if (_generatedTicket != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.teal.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '✅ Phiếu hỗ trợ đã sao chép sẵn — chỉ cần mở Zalo và bấm Dán (Paste):',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(_generatedTicket!, style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _installPwa() async {
    final outcome = await promptPwaInstall();
    if (!mounted) return;
    setState(() => _installMessage = switch (outcome) {
      'accepted' => 'Đã chấp nhận cài đặt. Tìm Sổ Tay HKD trong danh sách ứng dụng.',
      'dismissed' => 'Bạn có thể cài lại từ menu của trình duyệt.',
      _ => 'Hãy dùng menu của trình duyệt theo hướng dẫn bên dưới.',
    });
  }

  Widget _buildPwaInstallTab() {
    final state = pwaInstallState;
    final theme = Theme.of(context);
    final appUrl = kIsWeb ? Uri.base.resolve('.').toString() : _appLiveUrl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Cài Sổ Tay HKD',
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          state == 'installed'
              ? 'Bạn đang mở ứng dụng đã cài.'
              : 'Thêm biểu tượng ứng dụng để mở nhanh từ màn hình chính.',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (state == 'ready') ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _installPwa,
            icon: const Icon(Icons.install_mobile),
            label: const Text('Cài ứng dụng'),
          ),
        ],
        if (_installMessage case final message?) ...[
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(message)),
        ],
        if (state != 'installed') ...[
          const SizedBox(height: 16),
          _buildInstallCard(
            icon: Icons.phone_iphone,
            title: 'Safari trên iPhone và iPad',
            steps: const [
              '1. Mở đường dẫn trong Safari, sau đó chọn Chia sẻ.',
              '2. Chọn Thêm vào màn hình chính rồi bấm Thêm.',
            ],
          ),
          const SizedBox(height: 8),
          _buildInstallCard(
            icon: Icons.install_desktop,
            title: 'Chrome hoặc Edge',
            steps: const [
              '1. Mở ứng dụng trong trình duyệt và mở menu hoặc biểu tượng cài trên thanh địa chỉ.',
              '2. Chọn Cài đặt ứng dụng hoặc Thêm vào màn hình chính.',
            ],
          ),
        ],
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: appUrl));
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Đã sao chép đường dẫn ứng dụng')),
            );
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Sao chép đường dẫn'),
        ),
      ],
    );
  }

  Widget _buildInstallCard({
    required IconData icon,
    required String title,
    required List<String> steps,
  }) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final step in steps)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(step, style: theme.textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}
