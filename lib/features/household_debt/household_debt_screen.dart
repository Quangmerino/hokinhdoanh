import 'package:flutter/material.dart';
import '../../core/controllers/business_controller.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/modern_ui.dart';
import 'dialogs/add_debt_dialog.dart';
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
    final confirmed = await confirmDanger(
      context,
      title: 'Xác nhận xóa Hộ Gia Đình?',
      message:
          'Bạn có chắc chắn muốn xóa sổ nợ của "${hh.name}"?'
          '${hh.currentDebt > 0 ? '\n⚠️ Cảnh báo: Hộ này vẫn còn dư nợ ${AppFormatters.formatVnd(hh.currentDebt)}!' : ''}'
          '${hh.containerOwed > 0 ? '\n⚠️ Cảnh báo: Hộ này vẫn đang giữ ${hh.containerOwed} vỏ bình/két!' : ''}',
      confirmLabel: 'Xóa',
    );
    if (!confirmed) return;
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
        if (!AppFormatters.matchesSearch(
            '${h.name} ${h.headName} ${h.phone}', _searchQuery)) {
          return false;
        }
      }
      return true;
    }).toList();

    final selectedHh = ctrl.households.where((h) => h.id == ctrl.selectedHouseholdId).firstOrNull ??
        filteredHouseholds.firstOrNull ??
        ctrl.households.firstOrNull;

    _ensureLedgerLoaded(selectedHh);

    final semantic = context.appColors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final pagePad = AppLayout.pagePadding(width);
        final cardPad = AppLayout.cardPadding(width);
        final gap = AppLayout.gap(width);

        final householdListCard = Card(
          child: Padding(
            padding: cardPad,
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
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => showHouseholdDialog(context, ctrl),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                      label: const Text('+ Thêm Hộ GĐ'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (ctrl.households.isNotEmpty) ...[
                  SizedBox(
                    height: AppLayout.inputHeight,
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
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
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
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: ModernEmptyState(
                      icon: Icons.people_outline_rounded,
                      title: 'Chưa có hộ gia đình nào',
                      message: 'Bấm "+ Thêm Hộ GĐ" để bắt đầu theo dõi công nợ và vỏ bình.',
                    ),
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
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      selected: isSelected,
                      selectedTileColor: isDark ? Colors.teal.shade900.withValues(alpha: 0.3) : Colors.teal.shade50,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onTap: () {
                        setState(() => ctrl.selectedHouseholdId = h.id);
                        _lastLoadedLedgerHhId = h.id;
                        ctrl.loadHouseholdLedger(h.id);
                      },
                      title: Text(
                        h.name,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'Chủ hộ: ${h.headName} • SĐT: ${h.phone.isEmpty ? "---" : h.phone}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                h.currentDebt > 0 ? AppFormatters.formatVnd(h.currentDebt) : 'Hết nợ',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: h.currentDebt > 0 ? Colors.deepOrange : Colors.green,
                                ),
                              ),
                              if (h.containerOwed > 0)
                                Text('Giữ ${h.containerOwed} vỏ', style: const TextStyle(fontSize: 11, color: Colors.blue)),
                            ],
                          ),
                          if (h.currentDebt > 0 || h.containerOwed > 0) ...[
                            const SizedBox(width: 2),
                            IconButton(
                              tooltip: 'Thu nợ nhanh',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.payments_outlined, size: 18, color: Colors.teal),
                              onPressed: () => showCollectDebtDialog(context, ctrl, h),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );

        final ledgerDetailCard = selectedHh == null
            ? const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: ModernEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Chọn một hộ gia đình',
                    message: 'Chi tiết sổ cái mua chịu, trả nợ và nhắc nợ VietQR sẽ hiển thị tại đây.',
                  ),
                ),
              )
            : Card(
                child: Padding(
                  padding: cardPad,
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
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.refresh, size: 18),
                            onPressed: () => ctrl.loadHouseholdLedger(selectedHh.id),
                          ),
                          IconButton(
                            tooltip: 'Sửa thông tin hộ',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => showHouseholdDialog(context, ctrl, editHh: selectedHh),
                          ),
                          if (ctrl.isOwner)
                            IconButton(
                              tooltip: 'Xóa hộ gia đình',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                              padding: EdgeInsets.zero,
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
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            onPressed: () => showCollectDebtDialog(context, ctrl, selectedHh),
                            icon: const Icon(Icons.payments_outlined, size: 17),
                            label: const Text('Thu Nợ / Trả Vỏ'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            onPressed: () => showAddDebtDialog(context, ctrl, selectedHh),
                            icon: const Icon(Icons.note_add_outlined, size: 17),
                            label: const Text('+ Ghi nợ'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            onPressed: () => showVietQrZaloDialog(context, ctrl, selectedHh),
                            icon: const Icon(Icons.qr_code_2_rounded, size: 17),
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
              );

        return ListView(
          padding: pagePad,
          children: [
            ResponsiveKpiGrid(
              maxColumns: 2,
              minItemWidth: 165,
              spacing: gap,
              children: [
                ModernKpiCard(
                  label: 'Tổng nợ phải thu',
                  value: AppFormatters.formatVnd(ctrl.totalHouseholdDebt),
                  icon: Icons.account_balance_wallet_rounded,
                  accentColor: semantic.warning,
                  accentBg: semantic.warningBg,
                  subtitle: '${ctrl.households.where((h) => h.currentDebt > 0).length} hộ đang nợ',
                ),
                ModernKpiCard(
                  label: 'Vỏ / bao bì đang giữ',
                  value: '${ctrl.totalContainerOwed} vỏ',
                  icon: Icons.propane_tank_rounded,
                  accentColor: semantic.info,
                  accentBg: semantic.infoBg,
                  subtitle: '${ctrl.households.where((h) => h.containerOwed > 0).length} hộ giữ vỏ',
                ),
              ],
            ),
            SizedBox(height: gap),
            ResponsiveTwoPane(
              left: householdListCard,
              right: ledgerDetailCard,
              leftFlex: 5,
              rightFlex: 7,
              gap: gap,
            ),
          ],
        );
      },
    );
  }
}
