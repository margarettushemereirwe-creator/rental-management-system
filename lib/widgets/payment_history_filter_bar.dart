import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../utils/constants.dart';
import '../utils/payment_history_filter.dart';

/// Period + outcome chips for landlord / caretaker payment history.
class PaymentHistoryFilterBar extends StatelessWidget {
  const PaymentHistoryFilterBar({
    super.key,
    required this.selectedPeriod,
    required this.onPeriodChanged,
    required this.selectedOutcome,
    required this.onOutcomeChanged,
    required this.specificCalendarDate,
    required this.onSpecificDateChanged,
    this.onPrint,
  });

  final PaymentHistoryPeriod selectedPeriod;
  final ValueChanged<PaymentHistoryPeriod> onPeriodChanged;

  final PaymentOutcomeFilter selectedOutcome;
  final ValueChanged<PaymentOutcomeFilter> onOutcomeChanged;

  /// Date used when [selectedPeriod] is [PaymentHistoryPeriod.specificDate] (date-only).
  final DateTime specificCalendarDate;
  final ValueChanged<DateTime> onSpecificDateChanged;

  /// Optional print action (same filters as the list).
  final VoidCallback? onPrint;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.22)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.filter_alt_outlined, size: 22, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Payment history',
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onPrint != null)
                  IconButton(
                    icon: const Icon(Icons.print_outlined),
                    tooltip: 'Print current list (PDF table)',
                    color: AppColors.primary,
                    onPressed: onPrint,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Status',
              style: AppTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              selectedOutcome.hint,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final o in PaymentOutcomeFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: Icon(
                          o.icon,
                          size: 16,
                          color: selectedOutcome == o ? Colors.white : AppColors.primary,
                        ),
                        label: Text(o.label),
                        selected: selectedOutcome == o,
                        onSelected: (_) => onOutcomeChanged(o),
                        selectedColor: AppColors.primary,
                        checkmarkColor: Colors.white,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color: selectedOutcome == o
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight:
                              selectedOutcome == o ? FontWeight.w600 : FontWeight.w500,
                          fontSize: 13,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Period',
              style: AppTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              selectedPeriod == PaymentHistoryPeriod.specificDate
                  ? '${selectedPeriod.hint} • ${DateFormat.yMMMd().format(specificCalendarDate)}'
                  : selectedPeriod.hint,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in PaymentHistoryPeriod.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: Icon(
                          p.icon,
                          size: 16,
                          color: selectedPeriod == p ? Colors.white : AppColors.primary,
                        ),
                        label: Text(p.label),
                        selected: selectedPeriod == p,
                        onSelected: (_) => onPeriodChanged(p),
                        selectedColor: AppColors.primary,
                        checkmarkColor: Colors.white,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color:
                              selectedPeriod == p ? Colors.white : AppColors.textPrimary,
                          fontWeight:
                              selectedPeriod == p ? FontWeight.w600 : FontWeight.w500,
                          fontSize: 13,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (selectedPeriod == PaymentHistoryPeriod.specificDate) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                  label: Text(
                    'Change date (${DateFormat.yMMMd().format(specificCalendarDate)})',
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: specificCalendarDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                    );
                    if (picked != null) {
                      onSpecificDateChanged(
                        DateTime(picked.year, picked.month, picked.day),
                      );
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
