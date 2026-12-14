import 'package:flutter/material.dart';
import '../utils/formatters.dart';

class QuickAmountChips extends StatelessWidget {
  final List<int> amounts;
  final ValueChanged<int> onSelectAmount;

  const QuickAmountChips({
    super.key,
    required this.amounts,
    required this.onSelectAmount,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: amounts.map((amount) {
        return ActionChip(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
          visualDensity: VisualDensity.compact,
          label: Text(
            AppFormatters.formatCompact(amount),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
          onPressed: () => onSelectAmount(amount),
        );
      }).toList(),
    );
  }
}
