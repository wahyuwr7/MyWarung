import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/date_range.dart';

/// Chips to pick the report period: today, yesterday, this month, last
/// month, or a custom range.
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.range,
    required this.onChanged,
  });

  final DateRange range;
  final ValueChanged<DateRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final presets = <String, DateRange>{
      'Hari ini': DateRange.day(now),
      'Kemarin': DateRange.day(DateTime(now.year, now.month, now.day - 1)),
      'Bulan ini': DateRange.month(now),
      'Bulan lalu': DateRange.month(DateTime(now.year, now.month - 1)),
    };
    final isCustom = !presets.containsValue(range);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final entry in presets.entries) ...[
                ChoiceChip(
                  label: Text(entry.key),
                  selected: entry.value == range,
                  onSelected: (_) => onChanged(entry.value),
                ),
                const SizedBox(width: 8),
              ],
              ChoiceChip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: const Text('Pilih tanggal'),
                selected: isCustom,
                onSelected: (_) => _pickCustom(context),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(
            range.label,
            style: const TextStyle(
                color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Future<void> _pickCustom(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: range.start, end: range.lastDay),
      locale: const Locale('id', 'ID'),
    );
    if (picked != null) onChanged(DateRange.days(picked.start, picked.end));
  }
}
