import 'package:flutter/material.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/models/models.dart';
import '../../core/utils/formatters.dart';
import 'dialogs/collect_debt_dialog.dart';
import 'dialogs/household_dialog.dart';
import 'dialogs/vietqr_zalo_dialog.dart';

class HouseholdDebtScreen extends StatefulWidget {
  final BusinessController controller;

  const HouseholdDebtScreen({super.key, required this.controller});

  @override
  State<HouseholdDebtScreen> createState() => _HouseholdDebtScreenState();
}

class _HouseholdDebtScreenState extends State<HouseholdDebtScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _filterMode = 'ALL'; // 'ALL', 'DEBT', 'SHELL'
  int? _lastLoadedLedgerHhId;

  BusinessController get ctrl => widget.controller;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _ensureLedgerLoaded(HouseholdModel? hh) {
    if (hh == null) return;
    if (_lastLoadedLedgerHhId != hh.id) {
      _lastLoadedLedgerHhId = hh.id;
      if (hh.ledger.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ctrl.loadHouseholdLedger(hh.id);
        });
      }
    }
  }

  Future<void> _confirmDeleteHousehold(HouseholdModel hh) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa Hộ Gia Đình?'),
        content: Text(
          'Bạn có chắc chắn muốn xóa sổ nợ của "${hh.name}"?'
          '${hh.currentDebt > 0 ? '\n⚠️ Cảnh báo: Hộ này vẫn còn dư nợ ${AppFormatters.formatVnd(hh.currentDebt)}!' : ''}'
          '${hh.containerOwed > 0 ? '\n⚠️ Cảnh báo: Hộ này vẫn đang giữ ${hh.containerOwed} vỏ bình/két!' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final err = await ctrl.deleteHousehold(hh.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Đã xóa sổ nợ của "${hh.name}"'),
        backgroundColor: err != null ? Colors.red.shade700 : Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filteredHouseholds = ctrl.households.where((h) {
      if (_filterMode == 'DEBT' && h.currentDebt <= 0) return false;
      if (_filterMode == 'SHELL' && h.containerOwed <= 0) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!h.name.toLowerCase().contains(q) &&
            !h.headName.toLowerCase().contains(q) &&
            !h.phone.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    final selectedHh = ctrl.households.where((h) => h.id == ctrl.selectedHouseholdId).firstOrNull ??
        filteredHouseholds.firstOrNull ??
        ctrl.households.firstOrNull;

    _ensureLedgerLoaded(selectedHh);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // KPI Summary Row
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                context,
                'Tổng Nợ Phải Thu',
                AppFormatters.formatVnd(ctrl.totalHouseholdDebt),
                Colors.amber.shade800,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMetricCard(
                context,
                'Vỏ / Bao Bì Giữ',
                '${ctrl.totalContainerOwed} vỏ',
                Colors.blue.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Household List Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '👨‍👩‍👧‍👦 Danh Sách Hộ Gia Đình (${filteredHouseholds.length}/${ctrl.households.length})',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () => showHouseholdDialog(context, ctrl),
                      icon: const Icon(Icons.person_add_alt_1, size: 16),
                      label: const Text('+ Thêm Hộ GĐ'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (ctrl.households.isNotEmpty) ...[
                  SizedBox(
                    height: 40,
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Tìm tên hộ, chủ hộ, SĐT...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Tất cả', style: TextStyle(fontSize: 11)),
                        selected: _filterMode == 'ALL',
                        onSelected: (_) => setState(() => _filterMode = 'ALL'),
                      ),
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Đang nợ tiền', style: TextStyle(fontSize: 11)),
                        selected: _filterMode == 'DEBT',
                        onSelected: (_) => setState(() => _filterMode = 'DEBT'),
                      ),
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('Đang giữ vỏ', style: TextStyle(fontSize: 11)),
                        selected: _filterMode == 'SHELL',
                        onSelected: (_) => setState(() => _filterMode = 'SHELL'),
                      ),
                    ],
                  ),
                ],
                const Divider(),
                if (ctrl.households.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('Chưa có Hộ gia đình nào. Hãy bấm "+ Thêm Hộ GĐ" để tự tạo sổ nợ.')),
                  )
                else if (filteredHouseholds.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: Text('Không có Hộ gia đình nào khớp bộ lọc.')),
                  )
                else
                  ...filteredHouseholds.map((h) {
                    final isSelected = selectedHh?.id == h.id;
                    return ListTile(
                      selected: isSelected,
                      selectedTileColor: isDark ? Colors.teal.shade900.withValues(alpha: 0.3) : Colors.teal.shade50,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      onTap: () {
                        setState(() => ctrl.selectedHouseholdId = h.id);
                        _lastLoadedLedgerHhId = h.id;
                        ctrl.loadHouseholdLedger(h.id);
                      },
                      title: Text(h.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Chủ hộ: ${h.headName} • SĐT: ${h.phone.isEmpty ? "---" : h.phone}'),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            h.currentDebt > 0 ? AppFormatters.formatVnd(h.currentDebt) : 'Hết nợ',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: h.currentDebt > 0 ? Colors.deepOrange : Colors.green,
                            ),
                          ),
                          if (h.containerOwed > 0)
                            Text('Giữ ${h.containerOwed} vỏ', style: const TextStyle(fontSize: 11, color: Colors.blue)),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Selected Household Ledger Detail
        if (selectedHh != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          selectedHh.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tải lại lịch sử công nợ',
                        icon: const Icon(Icons.refresh, size: 18),
                        onPressed: () => ctrl.loadHouseholdLedger(selectedHh.id),
                      ),
                      IconButton(
                        tooltip: 'Sửa thông tin hộ',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => showHouseholdDialog(context, ctrl, editHh: selectedHh),
                      ),
                      if (ctrl.isOwner)
                        IconButton(
                          tooltip: 'Xóa hộ gia đình',
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                          onPressed: () => _confirmDeleteHousehold(selectedHh),
                        ),
                    ],
                  ),
                  Text('Thành viên mua hàng: ${selectedHh.members.join(", ")}', style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => showCollectDebtDialog(context, ctrl, selectedHh),
                        icon: const Icon(Icons.payments_outlined, size: 16),
                        label: const Text('Thu Nợ / Trả Vỏ'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => showVietQrZaloDialog(context, ctrl, selectedHh),
                        icon: const Icon(Icons.qr_code_2, size: 16),
                        label: const Text('Nhắc nợ VietQR'),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  const Text(
                    '📜 Sổ Cái Lịch Sử Mua Chịu & Trả Nợ',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  if (selectedHh.ledger.isEmpty)
                    const Text('Chưa có phát sinh công nợ nào.', style: TextStyle(fontSize: 12, color: Colors.grey))
                  else
                    ...selectedHh.ledger.map((entry) {
                      final isPlus = entry.changeAmount > 0;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${entry.dateStr} • 👤 ${entry.actorName}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        subtitle: Text(entry.description, style: const TextStyle(fontSize: 12)),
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
                              'Dư nợ: ${AppFormatters.formatVnd(entry.balanceAfter)}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMetricCard(BuildContext context, String label, String value, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF152238) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black54)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
