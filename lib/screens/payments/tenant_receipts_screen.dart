import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/payment_model.dart';
import '../../models/tenant_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/payment_service.dart';
import '../../services/tenant_service.dart';
import '../../utils/app_bar_leading.dart';
import '../../utils/constants.dart';
import '../../widgets/common/app_drawer.dart';
import 'paid_rent_payments_list.dart';

/// Tenant-only: successful (paid) rent payments and receipt links.
/// [PaymentsScreen] (`/payments`) is for paying rent and full payment history.
class TenantReceiptsScreen extends StatelessWidget {
  const TenantReceiptsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Receipts'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: const Center(child: Text('Please sign in')),
      );
    }

    if (user.role != UserRole.tenant) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Receipts'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingLarge),
            child: Text(
              'Receipts are available on the tenant account.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final tenantService = TenantService();
    final paymentService = PaymentService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Receipts'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: FutureBuilder<TenantModel?>(
        future: tenantService.getTenantByUserId(user.id),
        builder: (context, tenantSnap) {
          if (tenantSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final tenant = tenantSnap.data;
          if (tenant == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Text(
                  'No active tenancy found for your account.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return StreamBuilder<List<PaymentModel>>(
            stream: paymentService.streamSuccessfulPaymentsByTenant(tenant.id),
            builder: (context, paySnap) {
              if (paySnap.connectionState == ConnectionState.waiting &&
                  !paySnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final payments = paySnap.data ?? [];
              return SuccessfulRentPaymentsList(
                payments: payments,
                emptyMessage:
                    'Completed rent payments appear here with receipt links, most recent first.',
                propertyNameOverride: null,
                headerTitle: 'Successful payments',
                emptyStateIcon: Icons.receipt_long_outlined,
              );
            },
          );
        },
      ),
    );
  }
}
