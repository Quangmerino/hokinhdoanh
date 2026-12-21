import 'package:flutter/material.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/utils/validators.dart';

void showStaffManagementDialog(BuildContext context, BusinessController ctrl) {
  showDialog(
    context: context,
    builder: (_) => _StaffManagementDialog(ctrl: ctrl),
  );
}

class _StaffManagementDialog extends StatefulWidget {
  final BusinessController ctrl;

  const _StaffManagementDialog({required this.ctrl});

  @override
  State<_StaffManagementDialog> createState() => _StaffManagementDialogState();
}

class _StaffManagementDialogState extends State<_StaffManagementDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    widget.ctrl.loadStaffAccounts();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAddStaff() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final err = await widget.ctrl.createStaffAccount(
      fullName: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      password: _passCtrl.text,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: Colors.red.shade700, behavior: SnackBarBehavior.floating),
      );
      return;
    }

    _nameCtrl.clear();
    _phoneCtrl.clear();
    _passCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ Đã tạo tài khoản Người bán dùng chung cửa hàng!'),
        backgroundColor: Color(0xFF0F766E),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.groups_outlined, color: Color(0xFF0F766E)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Người Bán / Nhân Viên Dùng Chung',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.teal.shade900.withValues(alpha: 0.3) : const Color(0xFFE0F2F1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '👨‍👩‍👧‍👦 Tạo tài khoản riêng cho người thân hoặc nhân viên phụ bán trên điện thoại của họ:\n'
                    '• Dùng chung kho hàng & sổ nợ thời gian thực.\n'
                    '• Tự động ẨN Giá vốn, Lãi gộp/Lãi ròng và KHÓA quyền Xóa dữ liệu.',
                    style: TextStyle(fontSize: 11, height: 1.4),
                  ),
                ),
                const SizedBox(height: 12),

                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Họ tên người bán *',
                          hintText: 'VD: Cô Lan, Con trai út...',
                          isDense: true,
                        ),
                        validator: (v) => Validators.required(v, 'Nhập họ tên'),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Số điện thoại đăng nhập *',
                          hintText: 'VD: 0912345678',
                          isDense: true,
                        ),
                        validator: Validators.requiredPhone,
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Mật khẩu đăng nhập (≥ 6 ký tự) *',
                          isDense: true,
                        ),
                        validator: Validators.password,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _isSaving ? null : _handleAddStaff,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.person_add_alt_1, size: 18),
                          label: Text(_isSaving ? 'Đang tạo...' : '+ Thêm Tài Khoản Người Bán'),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 22),

                Text(
                  'Danh sách đang hoạt động (${widget.ctrl.staffAccounts.length}):',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 6),
                if (widget.ctrl.staffAccounts.isEmpty)
                  const Text('Chưa có tài khoản người bán phụ nào.', style: TextStyle(fontSize: 12, color: Colors.grey))
                else
                  ...widget.ctrl.staffAccounts.map((s) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        minLeadingWidth: 32,
                        horizontalTitleGap: 10,
                        leading: const CircleAvatar(radius: 16, child: Icon(Icons.person_outline, size: 18)),
                        title: Text(
                          s.fullName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          'SĐT: ${s.phone} • Quyền: Người bán',
                          style: const TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          tooltip: 'Thu hồi quyền truy cập',
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                          onPressed: () async {
                            final err = await widget.ctrl.deleteStaffAccount(s.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(err ?? 'Đã thu hồi quyền của ${s.fullName}'),
                                  backgroundColor: err != null ? Colors.red.shade700 : Colors.teal.shade700,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                        ),
                      )),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
        ],
      ),
    );
  }
}
