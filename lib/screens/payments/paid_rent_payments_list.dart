import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/payment_model.dart';
import '../../services/property_service.dart';
import '../../services/tenant_service.dart';
import '../../utils/constants.dart';
import '../../utils/payment_history_filter.dart';

/// Labels for a paid rent row (property + unit).
class PaidPaymentLabels {
  final String propertyName;
  final String unit;

  PaidPaymentLabels({required this.propertyName, required this.unit});
}

Future<PaidPaymentLabels> loadPaidPaymentLabels(
  PaymentModel p,
  String? propertyNameOverride,
) async {
  final propertyService = PropertyService();
  final tenantService = TenantService();

  final propertyName = propertyNameOverride?.trim().isNotEmpty == true
      ? propertyNameOverride!.trim()
      : ((await propertyService.getPropertyById(p.propertyId))?.name ?? '—');

  final tenant = await tenantService.getTenantById(p.tenantId);
  final unit = (tenant?.unitNumber ?? '').trim().isNotEmpty
      ? tenant!.unitNumber.trim()
      : '—';

  return PaidPaymentLabels(propertyName: propertyName, unit: unit);
}

/// One row: rent payment (any status) with optional property/unit lines and receipt for paid.
class PaidRentPaymentTile extends StatelessWidget {
  final PaymentModel payment;
  final String? propertyNameOverride;

  const PaidRentPaymentTile({
    super.key,
    required this.payment,
    required this.propertyNameOverride,
  });

  static String _fmtDate(DateTime? d) {
    if (d == null) return '—';
    return '${d.day}/${d.month}/${d.year}';
  }

  static String _statusLine(PaymentModel p) {
    switch (p.status) {
      case PaymentStatus.paid:
        return 'Paid';
      case PaymentStatus.pending:
        return 'Pending';
      case PaymentStatus.failed:
        return 'Failed';
      case PaymentStatus.cancelled:
        return 'Cancelled';
      case PaymentStatus.overdue:
        return 'Overdue';
    }
  }

  static (IconData, Color) _leadingForStatus(PaymentStatus s) {
    switch (s) {
      case PaymentStatus.paid:
        return (Icons.check_circle_outline, AppColors.success);
      case PaymentStatus.failed:
      case PaymentStatus.cancelled:
        return (Icons.cancel_outlined, AppColors.error);
      case PaymentStatus.pending:
      case PaymentStatus.overdue:
        return (Icons.schedule, AppColors.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PaidPaymentLabels>(
      future: loadPaidPaymentLabels(payment, propertyNameOverride),
      builder: (context, snap) {
        final labels = snap.data;
        final activityAt = activityTimestampForHistoryPeriod(payment);
        final expiry = _fmtDate(payment.periodEnd);
        final isPaid = payment.status == PaymentStatus.paid;
        final leading = _leadingForStatus(payment.status);

        final detailLine = labels == null
            ? '${_statusLine(payment)} • ${_fmtDate(activityAt)} • ${payment.method.displayName}'
            : '${labels.propertyName}\n'
                'Unit ${labels.unit} • ${_statusLine(payment)} • ${_fmtDate(activityAt)} • ${payment.method.displayName}\n'
                '${isPaid ? 'Rent valid until $expiry' : 'Due ${_fmtDate(payment.dueDate)}'}';

        return Card(
          margin: const EdgeInsets.only(bottom: AppSizes.paddingSmall),
          child: ListTile(
            isThreeLine: true,
            leading: Icon(leading.$1, color: leading.$2),
            title: Text(
              '${payment.amount.toStringAsFixed(0)} ${payment.currency}',
              style: AppTextStyles.bodyMedium,
            ),
            subtitle: Text(
              detailLine,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            trailing: isPaid
                ? IconButton(
                    tooltip: 'Receipt',
                    icon: const Icon(Icons.receipt_long_outlined),
                    onPressed: () => context.push('/payments/receipt/${payment.id}'),
                  )
                : null,
            onTap: isPaid
                ? () => context.push('/payments/receipt/${payment.id}')
                : null,
          ),
        );
      },
    );
  }
}

/// Payment history list (any status): header + scrollable list of [PaidRentPaymentTile].
class SuccessfulRentPaymentsList extends StatelessWidget {
  final List<PaymentModel> payments;
  final String emptyMessage;
  final String? propertyNameOverride;
  final String headerTitle;
  /// Subtitle under [headerTitle] (e.g. "Most recent first" or period hint).
  final String listSubtitle;
  final IconData emptyStateIcon;

  const SuccessfulRentPaymentsList({
    super.key,
    required this.payments,
    required this.emptyMessage,
    required this.propertyNameOverride,
    this.headerTitle = 'Successful payments',
    this.listSubtitle = 'Most recent first',
    this.emptyStateIcon = Icons.payments_outlined,
  });

  @override
  Widget build(BuildContext context) {
    if (payments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingLarge),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                emptyStateIcon,
                size: 80,
                color: AppColors.textSecondary,
              ),
              const SizedBox(height: AppSizes.paddingMedium),
              Text(
                headerTitle,
                style: AppTextStyles.heading3.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSizes.paddingSmall),
              Text(
                emptyMessage,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.paddingLarge,
            AppSizes.paddingMedium,
            AppSizes.paddingLarge,
            AppSizes.paddingSmall,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(headerTitle, style: AppTextStyles.heading3),
              const SizedBox(height: 4),
              Text(
                listSubtitle,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium),
            itemCount: payments.length,
            itemBuilder: (context, index) {
              return PaidRentPaymentTile(
                payment: payments[index],
                propertyNameOverride: propertyNameOverride,
              );
            },
          ),
        ),
      ],
    );
  }
}
