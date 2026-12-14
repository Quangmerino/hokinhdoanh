import 'package:flutter/material.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/modern_ui.dart';

Future<void> showSupplierLedgerDialog(
  BuildContext context,
  BusinessController ctrl,
  SupplierModel supplier,
) async {
  await showDialog(
    context: context,
    builder: (ctx) => _SupplierLedgerDialog(ctrl: ctrl, supplier: supplier),
  );
}

class _SupplierLedgerDialog extends StatefulWidget {
  final BusinessController ctrl;
  final SupplierModel supplier;

  const _SupplierLedgerDialog({required this.ctrl, required this.supplier});

  @override
  State<_SupplierLedgerDialog> createState() => _SupplierLedgerDialogState();
}

class _SupplierLedgerDialogState extends State<_SupplierLedgerDialog> {
  List<SupplierLedgerEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await widget.ctrl.loadSupplierLedger(widget.supplier.id);
    if (!mounted) return;
    setState(() {
      _entries = res.entries;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.supplier;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.receipt_long_rounded, color: Colors.indigo),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sổ công nợ: ${s.name}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Dư nợ hiện tại: ${AppFormatters.formatVnd(s.payableDebt)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: s.payableDebt > 0 ? Colors.deepOrange : Colors.teal,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh, size: 18),
            onPressed: _load,
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        height: 360,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _entries.isEmpty
                ? const Center(
                    child: ModernEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'Chưa có phát sinh công nợ',
                      message: 'Các đơn nhập hàng ghi nợ và phiếu trả nợ NCC sẽ hiển thị tại đây.',
                    ),
                  )
                : ListView.separated(
                    itemCount: _entries.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, idx) {
                      final entry = _entries[idx];
                      final isPlus = entry.changeAmount > 0;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          entry.description.isEmpty
                              ? (isPlus ? 'Ghi nợ nhập hàng' : 'Thanh toán nợ NCC')
                              : entry.description,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        subtitle: Text(entry.dateStr, style: const TextStyle(fontSize: 11)),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${isPlus ? "+" : ""}${AppFormatters.formatVnd(entry.changeAmount)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isPlus ? Colors.deepOrange : Colors.green,
                              ),
                            ),
                            Text(
                              'Còn nợ: ${AppFormatters.formatVnd(entry.balanceAfter)}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      );
                    },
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
