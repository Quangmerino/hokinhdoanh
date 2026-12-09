import 'package:flutter/material.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/validators.dart';

void showCategoryDialog(
  BuildContext context,
  BusinessController ctrl, {
  CategoryNode? editCategory,
  int? defaultParentId,
}) {
  showDialog(
    context: context,
    builder: (_) => _CategoryDialog(
      ctrl: ctrl,
      editCategory: editCategory,
      defaultParentId: defaultParentId,
    ),
  );
}

class _CategoryDialog extends StatefulWidget {
  final BusinessController ctrl;
  final CategoryNode? editCategory;
  final int? defaultParentId;

  const _CategoryDialog({
    required this.ctrl,
    this.editCategory,
    this.defaultParentId,
  });

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  static const _suggestedIcons = [
    '📦', '📁', '🌾', '🥤', '🥩', '🥬', '🥫', '🍺', '💊', '⚡', '👕', '🛒', '🧴', '🥚', '🍞',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _iconCtrl;
  late final List<int> _forbiddenIds;
  int? _parentId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.editCategory?.name ?? '');
    _iconCtrl = TextEditingController(text: widget.editCategory?.icon ?? '📦');
    _forbiddenIds = widget.editCategory != null
        ? widget.ctrl.getCategorySubtreeIds(widget.editCategory!.id)
        : <int>[];
    final initialParent = widget.editCategory != null
        ? widget.editCategory!.parentId
        : (widget.defaultParentId ?? widget.ctrl.selectedCategoryId);
    _parentId = (initialParent != null &&
            !_forbiddenIds.contains(initialParent) &&
            widget.ctrl.categories.any((c) => c.id == initialParent))
        ? initialParent
        : null;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _iconCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final name = _nameCtrl.text.trim();
    final err = await widget.ctrl.saveCategory(
      editId: widget.editCategory?.id,
      name: name,
      icon: _iconCtrl.text.trim().isEmpty ? '📁' : _iconCtrl.text.trim(),
      parentId: _parentId,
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
        content: Text('Đã lưu danh mục: $name'),
        backgroundColor: Colors.teal.shade700,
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
            backgroundColor: isDark ? Colors.teal.shade900 : Colors.teal.shade100,
            child: Text(_iconCtrl.text.isEmpty ? '📁' : _iconCtrl.text, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.editCategory != null ? 'Sửa Danh Mục' : 'Tạo Danh Mục Mới',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<int?>(
                  initialValue: _parentId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Thuộc danh mục cha',
                    prefixIcon: Icon(Icons.account_tree_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('-- Danh mục gốc (Cấp 1) --')),
                    ...ctrl.categories
                        .where((c) => !_forbiddenIds.contains(c.id))
                        .map((c) => DropdownMenuItem<int?>(
                              value: c.id,
                              child: Text(ctrl.getCategoryDepthLabel(c), overflow: TextOverflow.ellipsis),
                            )),
                  ],
                  onChanged: (v) => setState(() => _parentId = v),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Tên danh mục *',
                    hintText: 'VD: Bia nước ngọt, Lương thực...',
                    prefixIcon: const Icon(Icons.label_outline),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    suffixIcon: _nameCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => setState(() => _nameCtrl.clear()),
                          )
                        : null,
                  ),
                  validator: (v) => Validators.required(v, 'Vui lòng nhập tên danh mục'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _iconCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Biểu tượng / Icon',
                    prefixIcon: Icon(Icons.emoji_emotions_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                const Text('Gợi ý nhanh icon:', style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _suggestedIcons.map((e) {
                    final isSel = _iconCtrl.text == e;
                    return InkWell(
                      onTap: () => setState(() => _iconCtrl.text = e),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSel
                              ? (isDark ? Colors.teal.shade800 : Colors.teal.shade100)
                              : (isDark ? const Color(0xFF1E293B) : Colors.grey.shade100),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSel ? Colors.teal : (isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                          ),
                        ),
                        child: Text(e, style: const TextStyle(fontSize: 16)),
                      ),
                    );
                  }).toList(),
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
          label: Text(_isSaving ? 'Đang lưu...' : 'Lưu Danh Mục'),
        ),
      ],
    );
  }
}
