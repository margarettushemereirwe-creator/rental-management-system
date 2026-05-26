import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../utils/constants.dart' show AppColors, AppSizes, AppTextStyles, PesaPalPrefsKeys;
import '../../utils/app_bar_leading.dart';
import '../../widgets/common/app_drawer.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../services/tenant_service.dart';
import '../../services/payment_service.dart';
import '../../services/caretaker_service.dart';
import '../../services/pesapal_functions_service.dart';
import '../../services/property_service.dart';
import '../../models/tenant_model.dart';
import '../../models/payment_model.dart';
import '../../utils/payment_history_filter.dart';
import '../../utils/payment_history_print.dart';
import '../../widgets/payment_history_filter_bar.dart';
import 'paid_rent_payments_list.dart';
import 'pesapal_checkout_webview_screen.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _monthsController = TextEditingController(text: '1');
  bool _isProcessing = false;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _pendingPaymentSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _listenPendingPesaPalPayment());
  }

  @override
  void dispose() {
    _monthsController.dispose();
    _pendingPaymentSub?.cancel();
    super.dispose();
  }

  Future<void> _listenPendingPesaPalPayment() async {
    final prefs = await SharedPreferences.getInstance();
    final paymentId = prefs.getString(PesaPalPrefsKeys.pendingPaymentId);
    if (paymentId == null || paymentId.isEmpty) return;

    await _pendingPaymentSub?.cancel();
    _pendingPaymentSub = FirebaseFirestore.instance
        .collection('payments')
        .doc(paymentId)
        .snapshots()
        .listen((docSnap) async {
      if (!docSnap.exists) return;
      final data = docSnap.data();
      if (data == null) return;

      final payment = PaymentModel.fromMap(data, docSnap.id);
      final status = payment.status;

      if (status == PaymentStatus.paid) {
        await prefs.remove(PesaPalPrefsKeys.pendingPaymentId);
        if (mounted) {
          final pid = docSnap.id;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('PesaPal payment confirmed. Thank you!'),
              backgroundColor: AppColors.success,
              action: SnackBarAction(
                label: 'Receipt',
                textColor: Colors.white,
                onPressed: () => context.push('/payments/receipt/$pid'),
              ),
            ),
          );
        }

        await _pendingPaymentSub?.cancel();
        _pendingPaymentSub = null;
      } else if (status == PaymentStatus.failed ||
          status == PaymentStatus.cancelled) {
        await prefs.remove(PesaPalPrefsKeys.pendingPaymentId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Payment ${status.name}'),
              backgroundColor: AppColors.error,
            ),
          );
        }

        await _pendingPaymentSub?.cancel();
        _pendingPaymentSub = null;
      }
    });
  }

  Future<void> _handlePesaPalPayment(TenantModel tenant, UserModel user) async {
    final months = int.tryParse(_monthsController.text) ?? 1;
    if (months < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Months must be at least 1'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final email = user.email.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account email is required for PesaPal. Please set it in Profile.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    final amount = tenant.monthlyRent * months;
    final paymentService = PaymentService();
    final pesapalFunctionsService = PesaPalFunctionsService();

    try {
      final rawRef = 'RENT-${tenant.id}-${DateTime.now().millisecondsSinceEpoch}'
          .replaceAll(RegExp(r'[^a-zA-Z0-9\-_.:]'), '');
      final merchantRef = rawRef.length > 50 ? rawRef.substring(0, 50) : rawRef;

      final paymentId = await paymentService.createRentPaymentForMonths(
        tenantId: tenant.id,
        propertyId: tenant.propertyId,
        landlordId: tenant.landlordId,
        monthlyRent: tenant.monthlyRent,
        months: months,
        method: PaymentMethod.pesaPal,
        tenantRentAnchorDate: tenant.createdAt,
      );

      final result = await pesapalFunctionsService.submitOrder(
        paymentId: paymentId,
        id: merchantRef,
        amount: amount,
        currency: 'UGX',
        description: 'Rent payment for $months month(s) - MRMS',
        email: email,
        phoneNumber: user.phoneNumber.isNotEmpty ? user.phoneNumber : null,
        firstName: user.fullName.split(' ').isNotEmpty ? user.fullName.split(' ').first : null,
        lastName: user.fullName.split(' ').length > 1 ? user.fullName.split(' ').last : null,
      );

      if (!result.isSuccess || result.redirectUrl.isEmpty) {
        throw result.message ?? result.error ?? 'Could not create PesaPal order';
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(PesaPalPrefsKeys.pendingPaymentId, paymentId);
      if (mounted) {
        _listenPendingPesaPalPayment();
      }

      final redirectUrl = result.redirectUrl.trim();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) =>
              PesaPalCheckoutWebViewScreen(checkoutUrl: redirectUrl),
          fullscreenDialog: true,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PesaPal error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final role = user?.role ?? UserRole.tenant;
    final bool isTenant = role == UserRole.tenant;
    final bool isCaretaker = role == UserRole.caretaker;
    final bool isLandlord = role == UserRole.landlord;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payments'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: isTenant && user != null
          ? _TenantPaymentsView(
              userId: user.id,
              user: user,
              monthsController: _monthsController,
              isProcessing: _isProcessing,
              onPayPesaPal: _handlePesaPalPayment,
            )
          : isCaretaker && user != null
              ? _CaretakerPaymentsView(userId: user.id)
              : isLandlord && user != null
                  ? _LandlordSuccessfulPaymentsView(landlordId: user.id)
                  : _GenericPaymentsPlaceholder(),
    );
  }
}

class _LandlordSuccessfulPaymentsView extends StatefulWidget {
  final String landlordId;

  const _LandlordSuccessfulPaymentsView({required this.landlordId});

  @override
  State<_LandlordSuccessfulPaymentsView> createState() =>
      _LandlordSuccessfulPaymentsViewState();
}

class _LandlordSuccessfulPaymentsViewState extends State<_LandlordSuccessfulPaymentsView> {
  String? _landlordId;
  Stream<List<PaymentModel>>? _paymentsStream;
  PaymentHistoryPeriod _period = PaymentHistoryPeriod.all;
  PaymentOutcomeFilter _outcome = PaymentOutcomeFilter.successful;
  DateTime _specificDate =
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  void _ensureStream() {
    if (_landlordId == widget.landlordId) return;
    _landlordId = widget.landlordId;
    _paymentsStream = PaymentService().getPaymentsByLandlord(widget.landlordId);
  }

  String _landlordEmptyMessage(
    List<PaymentModel> raw,
    List<PaymentModel> filtered,
  ) {
    if (raw.isEmpty) {
      return 'No payment records yet. Successful and failed rent attempts from your tenants will appear here.';
    }
    if (filtered.isEmpty) {
      if (_period == PaymentHistoryPeriod.specificDate) {
        return 'No payments on ${DateFormat.yMMMd().format(_specificDate)}. '
            'Try another date or choose "All" / another period.';
      }
      if (_period != PaymentHistoryPeriod.all) {
        return 'No payments in this period. Try "All" or another time range.';
      }
      switch (_outcome) {
        case PaymentOutcomeFilter.all:
          return 'No payments match this filter.';
        case PaymentOutcomeFilter.successful:
          return 'No successful payments in your history.';
        case PaymentOutcomeFilter.failed:
          return 'No failed or cancelled payments in your history.';
      }
    }
    return '';
  }

  String _landlordFilterSummary() {
    final buf = StringBuffer()
      ..write('Status: ${_outcome.label}')
      ..write(' • Period: ${_period.label}');
    if (_period == PaymentHistoryPeriod.specificDate) {
      buf.write(' (${DateFormat.yMMMd().format(_specificDate)})');
    }
    return buf.toString();
  }

  String _landlordListSubtitle(int count) {
    if (_period == PaymentHistoryPeriod.all && _outcome == PaymentOutcomeFilter.all) {
      return 'Most recent first';
    }
    if (_period == PaymentHistoryPeriod.specificDate) {
      return '$count payment(s) • ${_outcome.label} • ${DateFormat.yMMMd().format(_specificDate)}';
    }
    return '$count payment(s) • ${_outcome.label} • ${_period.label}';
  }

  String _landlordHeaderTitle() {
    switch (_outcome) {
      case PaymentOutcomeFilter.all:
        return 'Payment history';
      case PaymentOutcomeFilter.successful:
        return 'Successful payments';
      case PaymentOutcomeFilter.failed:
        return 'Failed / cancelled';
    }
  }

  Future<void> _printLandlordPdf(List<PaymentModel> working) async {
    try {
      await printPaymentHistoryPdf(
        payments: working,
        title: 'MRMS — Payment history (landlord)',
        filterSummary: _landlordFilterSummary(),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Print failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _ensureStream();

    return StreamBuilder<List<PaymentModel>>(
      stream: _paymentsStream,
      builder: (context, paySnap) {
        if (paySnap.connectionState == ConnectionState.waiting && !paySnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final raw = paySnap.data ?? [];
        var working = filterPaymentsByOutcome(raw, _outcome);
        working = filterPaymentsByHistoryPeriod(
          working,
          _period,
          specificCalendarDate: _specificDate,
        );
        working.sort(PaymentService.comparePaymentsByRecency);

        final emptyMessage = _landlordEmptyMessage(raw, working);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PaymentHistoryFilterBar(
              selectedPeriod: _period,
              onPeriodChanged: (p) => setState(() => _period = p),
              selectedOutcome: _outcome,
              onOutcomeChanged: (o) => setState(() => _outcome = o),
              specificCalendarDate: _specificDate,
              onSpecificDateChanged: (d) => setState(
                () => _specificDate = DateTime(d.year, d.month, d.day),
              ),
              onPrint:
                  working.isEmpty ? null : () => _printLandlordPdf(working),
            ),
            Expanded(
              child: SuccessfulRentPaymentsList(
                payments: working,
                emptyMessage: emptyMessage,
                propertyNameOverride: null,
                headerTitle: _landlordHeaderTitle(),
                listSubtitle: _landlordListSubtitle(working.length),
                emptyStateIcon: _outcome == PaymentOutcomeFilter.failed
                    ? Icons.error_outline
                    : Icons.payments_outlined,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CaretakerPaymentsView extends StatefulWidget {
  final String userId;

  const _CaretakerPaymentsView({required this.userId});

  @override
  State<_CaretakerPaymentsView> createState() => _CaretakerPaymentsViewState();
}

class _CaretakerPaymentsViewState extends State<_CaretakerPaymentsView> {
  PaymentHistoryPeriod _period = PaymentHistoryPeriod.all;
  PaymentOutcomeFilter _outcome = PaymentOutcomeFilter.successful;
  DateTime _specificDate =
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  String _caretakerEmptyMessage(
    List<PaymentModel> raw,
    List<PaymentModel> filtered,
  ) {
    if (raw.isEmpty) {
      return 'No payment records for this property yet. Successful and failed attempts will appear here.';
    }
    if (filtered.isEmpty) {
      if (_period == PaymentHistoryPeriod.specificDate) {
        return 'No payments on ${DateFormat.yMMMd().format(_specificDate)}. '
            'Try another date or choose "All" / another period.';
      }
      if (_period != PaymentHistoryPeriod.all) {
        return 'No payments in this period. Try "All" or another time range.';
      }
      switch (_outcome) {
        case PaymentOutcomeFilter.all:
          return 'No payments match this filter.';
        case PaymentOutcomeFilter.successful:
          return 'No successful payments in your history.';
        case PaymentOutcomeFilter.failed:
          return 'No failed or cancelled payments in your history.';
      }
    }
    return '';
  }

  String _caretakerFilterSummary(String? propertyLabel) {
    final buf = StringBuffer()
      ..write('Status: ${_outcome.label}')
      ..write(' • Period: ${_period.label}');
    if (_period == PaymentHistoryPeriod.specificDate) {
      buf.write(' (${DateFormat.yMMMd().format(_specificDate)})');
    }
    if (propertyLabel != null && propertyLabel.isNotEmpty) {
      buf.write(' • Property: $propertyLabel');
    }
    return buf.toString();
  }

  String _caretakerListSubtitle(int count) {
    if (_period == PaymentHistoryPeriod.all && _outcome == PaymentOutcomeFilter.all) {
      return 'Most recent first';
    }
    if (_period == PaymentHistoryPeriod.specificDate) {
      return '$count payment(s) • ${_outcome.label} • ${DateFormat.yMMMd().format(_specificDate)}';
    }
    return '$count payment(s) • ${_outcome.label} • ${_period.label}';
  }

  String _caretakerHeaderTitle() {
    switch (_outcome) {
      case PaymentOutcomeFilter.all:
        return 'Payment history';
      case PaymentOutcomeFilter.successful:
        return 'Successful payments';
      case PaymentOutcomeFilter.failed:
        return 'Failed / cancelled';
    }
  }

  Future<void> _printCaretakerPdf(
    List<PaymentModel> working,
    String? propertyName,
    String propertyId,
  ) async {
    try {
      await printPaymentHistoryPdf(
        payments: working,
        title: 'MRMS — Payment history (caretaker)',
        filterSummary: _caretakerFilterSummary(propertyName),
        propertyNameForSingleProperty: propertyName,
        singlePropertyId: propertyId,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Print failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final caretakerService = CaretakerService();
    final paymentService = PaymentService();
    final propertyService = PropertyService();

    return FutureBuilder(
      future: caretakerService.getCaretakerByUserId(widget.userId),
      builder: (context, caretakerSnap) {
        if (!caretakerSnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final caretaker = caretakerSnap.data;
        if (caretaker == null || caretaker.propertyId.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.paddingLarge),
              child: Text(
                'No property assigned. Payment records will appear here once you are assigned to a property.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return FutureBuilder(
          future: propertyService.getPropertyById(caretaker.propertyId),
          builder: (context, propSnap) {
            final propertyName = propSnap.data?.name;

            return StreamBuilder<List<PaymentModel>>(
              stream: paymentService.getPaymentsByProperty(caretaker.propertyId),
              builder: (context, paySnap) {
                if (paySnap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final raw = paySnap.data ?? [];
                var working = filterPaymentsByOutcome(raw, _outcome);
                working = filterPaymentsByHistoryPeriod(
                  working,
                  _period,
                  specificCalendarDate: _specificDate,
                );
                working.sort(PaymentService.comparePaymentsByRecency);

                final emptyMessage = _caretakerEmptyMessage(raw, working);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PaymentHistoryFilterBar(
                      selectedPeriod: _period,
                      onPeriodChanged: (p) => setState(() => _period = p),
                      selectedOutcome: _outcome,
                      onOutcomeChanged: (o) => setState(() => _outcome = o),
                      specificCalendarDate: _specificDate,
                      onSpecificDateChanged: (d) => setState(
                        () => _specificDate = DateTime(d.year, d.month, d.day),
                      ),
                      onPrint: working.isEmpty
                          ? null
                          : () => _printCaretakerPdf(
                                working,
                                propertyName,
                                caretaker.propertyId,
                              ),
                    ),
                    Expanded(
                      child: SuccessfulRentPaymentsList(
                        payments: working,
                        emptyMessage: emptyMessage,
                        propertyNameOverride: propertyName,
                        headerTitle: _caretakerHeaderTitle(),
                        listSubtitle: _caretakerListSubtitle(working.length),
                        emptyStateIcon: _outcome == PaymentOutcomeFilter.failed
                            ? Icons.error_outline
                            : Icons.payments_outlined,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TenantPaymentsView extends StatelessWidget {
  final String userId;
  final UserModel user;
  final TextEditingController monthsController;
  final bool isProcessing;
  final Future<void> Function(TenantModel tenant, UserModel user) onPayPesaPal;

  const _TenantPaymentsView({
    required this.userId,
    required this.user,
    required this.monthsController,
    required this.isProcessing,
    required this.onPayPesaPal,
  });

  @override
  Widget build(BuildContext context) {
    final tenantService = TenantService();
    final paymentService = PaymentService();

    return FutureBuilder<TenantModel?>(
      future: tenantService.getTenantByUserId(userId),
      builder: (context, tenantSnapshot) {
        if (tenantSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final tenant = tenantSnapshot.data;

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
          stream: paymentService.getPaymentsByTenant(tenant.id),
          builder: (context, paymentSnapshot) {
            final payments = paymentSnapshot.data ?? [];

            DateTime? coverageEnd;
            for (final p in payments) {
              if (p.status == PaymentStatus.paid && p.periodEnd != null) {
                if (coverageEnd == null || p.periodEnd!.isAfter(coverageEnd)) {
                  coverageEnd = p.periodEnd;
                }
              }
            }

            final now = DateTime.now();
            double balance = 0;
            if (coverageEnd == null || coverageEnd.isBefore(now)) {
              balance = tenant.monthlyRent;
            }

            String expiryText = '--';
            if (coverageEnd != null) {
              expiryText =
                  '${coverageEnd.day}/${coverageEnd.month}/${coverageEnd.year}';
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.paddingLarge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSizes.paddingMedium),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rent Status',
                            style: AppTextStyles.heading3,
                          ),
                          const SizedBox(height: AppSizes.paddingSmall),
                          Text(
                            'Monthly Rent: ${tenant.monthlyRent.toStringAsFixed(0)} UGX',
                            style: AppTextStyles.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Outstanding Balance: ${balance.toStringAsFixed(0)} UGX',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: balance > 0
                                  ? AppColors.error
                                  : AppColors.success,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Rent Expiry: $expiryText',
                            style: AppTextStyles.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingLarge),
                  Text(
                    'Pay Rent',
                    style: AppTextStyles.heading3,
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: monthsController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Months to pay',
                            prefixIcon:
                                const Icon(Icons.calendar_month_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                  AppSizes.borderRadius),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizes.paddingMedium),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Total: ${(tenant.monthlyRent * (int.tryParse(monthsController.text) ?? 1)).toStringAsFixed(0)} UGX',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),
                  OutlinedButton.icon(
                    onPressed: isProcessing ? null : () => onPayPesaPal(tenant, user),
                    icon: const Icon(Icons.payment),
                    label: const Text('Pay with PesaPal'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingLarge),
                  Text(
                    'Payment history',
                    style: AppTextStyles.heading3,
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),
                  if (payments.isEmpty)
                    Center(
                      child: Text(
                        'No payments recorded yet.',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  else
                    Column(
                      children: payments.map((p) {
                        final isPaid = p.status == PaymentStatus.paid;
                        final isFailed = p.status == PaymentStatus.failed ||
                            p.status == PaymentStatus.cancelled;

                        final statusColor = isPaid
                            ? AppColors.success
                            : isFailed
                                ? AppColors.error
                                : AppColors.warning;

                        final statusText = isPaid
                            ? 'Paid'
                            : isFailed
                                ? (p.status == PaymentStatus.failed
                                    ? 'Failed'
                                    : 'Cancelled')
                                : (p.isOverdue ? 'Overdue' : 'Pending');
                        final date = p.paidDate ?? p.dueDate;
                        final dateText =
                            '${date.day}/${date.month}/${date.year}';

                        return Card(
                          child: ListTile(
                            leading: Icon(
                              isPaid
                                  ? Icons.check_circle_outline
                                  : Icons.schedule_outlined,
                              color: statusColor,
                            ),
                            title: Text(
                              '${p.amount.toStringAsFixed(0)} UGX',
                              style: AppTextStyles.bodyMedium,
                            ),
                            subtitle: Text(
                              'Status: $statusText • Date: $dateText',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            trailing: isPaid
                                ? IconButton(
                                    tooltip: 'Receipt',
                                    icon:
                                        const Icon(Icons.receipt_long_outlined),
                                    onPressed: () => context.push(
                                      '/payments/receipt/${p.id}',
                                    ),
                                  )
                                : null,
                            onTap: isPaid
                                ? () =>
                                    context.push('/payments/receipt/${p.id}')
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _GenericPaymentsPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.paddingLarge),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.payment_outlined,
              size: 80,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: AppSizes.paddingMedium),
            Text(
              'Payments',
              style: AppTextStyles.heading3.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.paddingSmall),
            Text(
              'Payment records and reports for landlords and caretakers will appear here.',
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
}









