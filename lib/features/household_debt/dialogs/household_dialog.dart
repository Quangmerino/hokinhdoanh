import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';

void showHouseholdDialog(
  BuildContext context,
  BusinessController ctrl, {
  HouseholdModel? editHh,
}) {
  showDialog(
    context: context,
    builder: (_) => _HouseholdDialog(ctrl: ctrl, editHh: editHh),
  );
}

class _HouseholdDialog extends StatefulWidget {
  final BusinessController ctrl;
  final HouseholdModel? editHh;

  const _HouseholdDialog({required this.ctrl, this.editHh});

  @override
  State<_HouseholdDialog> createState() => _HouseholdDialogState();
}

class _HouseholdDialogState extends State<_HouseholdDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _headCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _limitCtrl;
  late final TextEditingController _debtCtrl;
  late final TextEditingController _shellCtrl;
  late final TextEditingController _memCtrl;
  late bool _headEditedManually;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editHh;
    _nameCtrl = TextEditingController(text: edit?.name ?? '');
    _headCtrl = TextEditingController(text: edit?.headName ?? '');
    _phoneCtrl = TextEditingController(text: edit?.phone ?? '');
    _addrCtrl = TextEditingController(text: edit?.address ?? '');
    _limitCtrl = TextEditingController(
      text: CurrencyInputFormatter.format(edit?.creditLimit ?? 20000000),
    );
    _debtCtrl = TextEditingController(
      text: CurrencyInputFormatter.format(edit?.currentDebt ?? 0),
    );
    _shellCtrl = TextEditingController(text: (edit?.containerOwed ?? 0).toString());
    _memCtrl = TextEditingController(
      text: edit != null && edit.members.length > 1 ? edit.members.sublist(1).join(', ') : '',
    );
    _headEditedManually = edit != null && edit.headName.isNotEmpty;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _headCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    _limitCtrl.dispose();
    _debtCtrl.dispose();
    _shellCtrl.dispose();
    _memCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final extraMems = _memCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final name = _nameCtrl.text.trim();
    final err = await widget.ctrl.saveHousehold(
      editId: widget.editHh?.id,
      name: name,
      headName: _headCtrl.text.trim().isEmpty ? name : _headCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      address: _addrCtrl.text.trim(),
      creditLimit: AppFormatters.parseVnd(_limitCtrl.text),
      initDebt: widget.editHh?.currentDebt ?? AppFormatters.parseVnd(_debtCtrl.text),
      initContainerOwed: widget.editHh?.containerOwed ?? (int.tryParse(_shellCtrl.text.trim()) ?? 0),
      extraMembers: extraMems,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã lưu Hộ gia đình: $name'),
        backgroundColor: Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEdit = widget.editHh != null;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: isDark ? Colors.teal.shade900 : Colors.teal.shade100,
            child: Icon(Icons.family_restroom, color: isDark ? Colors.tealAccent : Colors.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isEdit ? 'Sửa Thông Tin Hộ GĐ' : 'Thêm Hộ Gia Đình Mới',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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
                    labelText: 'Tên Hộ gia đình / Khách hàng *',
                    hintText: 'VD: Hộ chú Hùng, Quán ăn chị Lan...',
                    prefixIcon: Icon(Icons.home_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  validator: (v) => Validators.required(v, 'Vui lòng nhập tên hộ gia đình'),
                  onChanged: (v) {
                    if (!_headEditedManually) {
                      _headCtrl.text = v;
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _headCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên Chủ hộ *',
                    hintText: 'VD: Nguyễn Văn Hùng',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  validator: (v) => Validators.required(v, 'Vui lòng nhập tên chủ hộ'),
                  onChanged: (_) => _headEditedManually = true,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Số điện thoại (Zalo nhắc nợ)',
                    hintText: 'VD: 0912345678',
                    prefixIcon: Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  validator: Validators.phone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Địa chỉ / Thôn / Xóm',
                    prefixIcon: Icon(Icons.location_on_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _limitCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Hạn mức cảnh báo công nợ',
                    prefixIcon: Icon(Icons.shield_outlined),
                    suffixText: 'VNĐ',
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  validator: (v) => Validators.nonNegativeCurrency(v, 'Hạn mức không hợp lệ'),
                ),
                const SizedBox(height: 12),
                if (!isEdit) ...[
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _debtCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            CurrencyInputFormatter(),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Dư nợ đầu kỳ',
                            suffixText: 'VNĐ',
                            border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                          ),
                          validator: (v) => Validators.nonNegativeCurrency(v, 'Dư nợ không âm'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _shellCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(
                            labelText: 'Vỏ đang giữ',
                            border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                          ),
                          validator: (v) => Validators.nonNegativeNumber(v, 'Không âm'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'ℹ️ Dư nợ hiện tại: ${AppFormatters.formatVnd(widget.editHh!.currentDebt)} • Giữ ${widget.editHh!.containerOwed} vỏ.\nĐể điều chỉnh công nợ/vỏ, hãy dùng nút "Thu Nợ / Trả Vỏ" để bảo toàn lịch sử sổ cái.',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ),
                ],
                TextFormField(
                  controller: _memCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Thành viên mua hộ (cách nhau bằng dấu phẩy)',
                    hintText: 'VD: Vợ chú Hùng, Con trai út',
                    prefixIcon: Icon(Icons.group_add_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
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
          label: Text(_isSaving ? 'Đang lưu...' : 'Lưu Hộ GĐ'),
        ),
      ],
    );
  }
}
