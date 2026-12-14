import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/quick_amount_chips.dart';

void showSupplierDialog(
  BuildContext context,
  BusinessController ctrl, {
  SupplierModel? editSupplier,
}) {
  showDialog(
    context: context,
    builder: (_) => _SupplierDialog(ctrl: ctrl, editSupplier: editSupplier),
  );
}

class _SupplierDialog extends StatefulWidget {
  final BusinessController ctrl;
  final SupplierModel? editSupplier;

  const _SupplierDialog({required this.ctrl, this.editSupplier});

  @override
  State<_SupplierDialog> createState() => _SupplierDialogState();
}

class _SupplierDialogState extends State<_SupplierDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _debtCtrl;
  late final Set<int> _selectedCats;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editSupplier;
    _nameCtrl = TextEditingController(text: edit?.name ?? '');
    _phoneCtrl = TextEditingController(text: edit?.phone ?? '');
    _addrCtrl = TextEditingController(text: edit?.address ?? '');
    _debtCtrl = TextEditingController(
      text: edit != null && edit.payableDebt > 0
          ? CurrencyInputFormatter.format(edit.payableDebt)
          : '0',
    );
    _selectedCats = <int>{
      ...(edit?.categoryIds ??
          (widget.ctrl.selectedCategoryId != null ? [widget.ctrl.selectedCategoryId!] : <int>[])),
    };
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    _debtCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final name = _nameCtrl.text.trim();
    final err = await widget.ctrl.saveSupplier(
      editId: widget.editSupplier?.id,
      name: name,
      phone: _phoneCtrl.text.trim(),
      address: _addrCtrl.text.trim(),
      payableDebt: AppFormatters.parseVnd(_debtCtrl.text),
      categoryIds: _selectedCats.toList(),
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
        content: Text('Đã lưu Nhà cung cấp: $name'),
        backgroundColor: Colors.indigo.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ctrl = widget.ctrl;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: isDark ? Colors.indigo.shade900 : Colors.indigo.shade100,
            child: Icon(Icons.local_shipping, color: isDark ? Colors.indigoAccent : Colors.indigo),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.editSupplier != null ? 'Sửa Nhà Cung Cấp' : 'Thêm Nhà Cung Cấp',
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
                    labelText: 'Tên Nhà cung cấp *',
                    hintText: 'VD: Đại lý bia Hà Nội, Cty Tân Hiệp Phát...',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                  validator: (v) => Validators.required(v, 'Vui lòng nhập tên nhà cung cấp'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Số điện thoại',
                    hintText: 'VD: 0987654321',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: Validators.phone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Địa chỉ / Ghi chú giao hàng',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                if (widget.editSupplier == null) ...[
                  TextFormField(
                    controller: _debtCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      CurrencyInputFormatter(),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Nợ phải trả NCC ban đầu',
                      prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                      suffixText: 'VNĐ',
                      suffixStyle: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.indigoAccent : Colors.indigo.shade700,
                      ),
                      helperText: 'Định dạng tự động (VD: 5.000.000 VNĐ)',
                    ),
                    validator: (v) => Validators.nonNegativeCurrency(v, 'Số nợ không hợp lệ'),
                  ),
                  const SizedBox(height: 8),
                  QuickAmountChips(
                    amounts: const [0, 1000000, 5000000, 10000000],
                    onSelectAmount: (amt) => setState(() => _debtCtrl.text = CurrencyInputFormatter.format(amt)),
                  ),
                ] else
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Nợ phải trả NCC hiện tại (chỉ đọc)',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                      helperText: 'Thay đổi công nợ qua Nhập kho hoặc nút Trả nợ NCC',
                    ),
                    child: Text(
                      AppFormatters.formatVnd(widget.editSupplier!.payableDebt),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(height: 14),
                const Text(
                  'Thuộc các danh mục cung ứng:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 4),
                if (ctrl.categories.isEmpty)
                  const Text(
                    'Chưa có danh mục nào. Bạn có thể tạo danh mục sau.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  )
                else
                  Container(
                    constraints: const BoxConstraints(maxHeight: 180),
                    decoration: BoxDecoration(
                      border: Border.all(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      children: ctrl.categories.map((c) {
                        return CheckboxListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          value: _selectedCats.contains(c.id),
                          title: Text(ctrl.getCategoryDepthLabel(c), style: const TextStyle(fontSize: 12)),
                          onChanged: (val) {
                            setState(() {
                              if (val == true) {
                                _selectedCats.add(c.id);
                              } else {
                                _selectedCats.remove(c.id);
                              }
                            });
                          },
                        );
                      }).toList(),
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
          label: Text(_isSaving ? 'Đang lưu...' : 'Lưu NCC'),
        ),
      ],
    );
  }
}
