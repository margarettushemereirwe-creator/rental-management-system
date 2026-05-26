import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../utils/constants.dart';
import '../../widgets/common/app_drawer.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../services/tenant_service.dart';
import '../../services/payment_service.dart';
import '../../services/property_service.dart';
import '../../services/caretaker_service.dart';
import '../../services/maintenance_service.dart';
import '../../services/user_document_service.dart';
import '../../models/tenant_model.dart';
import '../../models/user_document_model.dart';
import '../../models/payment_model.dart';
import '../../models/property_model.dart';
import '../../models/caretaker_model.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final role = user?.role ?? UserRole.landlord;
    final bool isTenant = role == UserRole.tenant;
    final bool isCaretaker = role == UserRole.caretaker;
    final bool isLandlord = role == UserRole.landlord;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      drawer: const AppDrawer(),
      body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSizes.paddingMedium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome Section
              Card(
              color: AppColors.primary,
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTenant
                          ? 'Welcome, ${user?.fullName.split(' ').first ?? 'Tenant'}'
                          : isCaretaker
                              ? 'Welcome, ${user?.fullName.split(' ').first ?? 'Caretaker'}'
                              : 'Welcome to MRMS',
                      style: AppTextStyles.heading2.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isTenant
                          ? 'Track your rent, payments and maintenance requests'
                          : isCaretaker
                              ? 'Manage your assigned property, tenants and payments'
                              : 'Manage your rental properties efficiently',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              ),
              const SizedBox(height: AppSizes.paddingLarge),

              // Quick Stats
              Text(
                isTenant
                    ? 'My Overview'
                    : isCaretaker
                        ? 'My Assignment'
                        : 'Quick Stats',
                style: AppTextStyles.heading3,
              ),
              const SizedBox(height: AppSizes.paddingMedium),
              if (isLandlord) ...[
                LandlordStatsRow(
                  onTapProperties: () => context.push('/properties'),
                  onTapTenants: () => context.push('/tenants'),
                  onTapPayments: () => context.push('/payments'),
                  onTapMaintenance: () => context.push('/maintenance'),
                  onTapDocuments: () => context.push('/documents'),
                ),
              ] else if (isCaretaker) ...[
                CaretakerStatsRow(
                onTapProperties: () => context.push('/properties'),
                onTapTenants: () => context.push('/tenants'),
                onTapPayments: () => context.push('/payments'),
                onTapMaintenance: () => context.push('/maintenance'),
                onTapDocuments: () => context.push('/documents'),
                ),
              ] else if (user != null) ...[
                TenantRentStatusRow(
                onTapPayments: () => context.push('/payments'),
                ),
                const SizedBox(height: AppSizes.paddingMedium),
                _TenantRequestsAndDocumentsRow(userId: user.id),
              ],
              const SizedBox(height: AppSizes.paddingLarge),

              // Quick Actions
              Text(
                'Quick Actions',
                style: AppTextStyles.heading3,
              ),
              const SizedBox(height: AppSizes.paddingMedium),
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth < 320 ? 1 : 2;
                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: AppSizes.paddingMedium,
                    mainAxisSpacing: AppSizes.paddingMedium,
                    childAspectRatio: crossAxisCount == 1 ? 3.5 : 1.0,
                    children: [
                if (isLandlord) ...[
                  _ActionCard(
                    title: 'Add Property',
                    icon: Icons.add_home,
                    color: AppColors.primary,
                    onTap: () => context.push('/properties/add'),
                  ),
                  _ActionCard(
                    title: 'Details',
                    icon: Icons.list_alt,
                    color: AppColors.accent,
                    onTap: () => context.push('/details'),
                  ),
                  _ActionCard(
                    title: 'View Documents',
                    icon: Icons.description,
                    color: AppColors.accent,
                    onTap: () => context.push('/documents'),
                  ),
                  _ActionCard(
                    title: 'Old documents',
                    icon: Icons.archive_outlined,
                    color: AppColors.warning,
                    onTap: () => context.push('/old-documents'),
                  ),
                  _ActionCard(
                    title: 'Reports',
                    icon: Icons.analytics,
                    color: AppColors.success,
                    onTap: () => context.push('/reports'),
                  ),
                  _ActionCard(
                    title: 'Settings',
                    icon: Icons.settings,
                    color: AppColors.textSecondary,
                    onTap: () => context.push('/profile'),
                  ),
                ] else if (isCaretaker) ...[
                  _ActionCard(
                    title: 'My Property',
                    icon: Icons.home_work_outlined,
                    color: AppColors.primary,
                    onTap: () => context.push('/properties'),
                  ),
                  _ActionCard(
                    title: 'Tenants',
                    icon: Icons.people_outlined,
                    color: AppColors.accent,
                    onTap: () => context.push('/tenants'),
                  ),
                  _ActionCard(
                    title: 'Payments',
                    icon: Icons.payment,
                    color: AppColors.success,
                    onTap: () => context.push('/payments'),
                  ),
                  _ActionCard(
                    title: 'Reports',
                    icon: Icons.analytics_outlined,
                    color: AppColors.success,
                    onTap: () => context.push('/reports'),
                  ),
                  _ActionCard(
                    title: 'Documents',
                    icon: Icons.description_outlined,
                    color: AppColors.warning,
                    onTap: () => context.push('/documents'),
                  ),
                  _ActionCard(
                    title: 'Profile',
                    icon: Icons.person_outline,
                    color: AppColors.textSecondary,
                    onTap: () => context.push('/profile'),
                  ),
                ] else ...[
                  _ActionCard(
                    title: 'Pay Rent',
                    icon: Icons.payment,
                    color: AppColors.primary,
                    onTap: () => context.push('/payments'),
                  ),
                  _ActionCard(
                    title: 'Request Maintenance',
                    icon: Icons.build,
                    color: AppColors.warning,
                    onTap: () => context.push('/maintenance'),
                  ),
                  _ActionCard(
                    title: 'Upload Documents',
                    icon: Icons.cloud_upload_outlined,
                    color: AppColors.accent,
                    onTap: () => context.push('/documents'),
                  ),
                  _ActionCard(
                    title: 'View Receipts',
                    icon: Icons.receipt_long_outlined,
                    color: AppColors.success,
                    onTap: () => context.push('/receipts'),
                  ),
                ],
              ],
            );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  /// When null, only [title] is shown under the icon (no numeric/stat line).
  final String? value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _StatCard({
    required this.title,
    this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingMedium),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: color),
              const SizedBox(height: AppSizes.paddingSmall),
              if (value != null) ...[
                Text(
                  value!,
                  style: AppTextStyles.heading2.copyWith(color: color),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  title,
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ] else
                Text(
                  title,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSizes.borderRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.paddingSmall,
              vertical: AppSizes.paddingMedium,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 40, color: color),
                const SizedBox(height: AppSizes.paddingSmall),
                Text(
                  title,
                  style: AppTextStyles.bodyMedium,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LandlordStatsRow extends StatefulWidget {
  final VoidCallback onTapProperties;
  final VoidCallback onTapTenants;
  final VoidCallback onTapPayments;
  final VoidCallback onTapMaintenance;
  final VoidCallback onTapDocuments;

  const LandlordStatsRow({
    super.key,
    required this.onTapProperties,
    required this.onTapTenants,
    required this.onTapPayments,
    required this.onTapMaintenance,
    required this.onTapDocuments,
  });

  @override
  State<LandlordStatsRow> createState() => _LandlordStatsRowState();
}

class _LandlordStatsRowState extends State<LandlordStatsRow> {
  String? _landlordId;
  Stream<List<PropertyModel>>? _propertiesStream;
  Stream<List<TenantModel>>? _tenantsStream;
  Stream<int>? _pendingMaintenanceCountStream;

  void _clearStreams() {
    _landlordId = null;
    _propertiesStream = null;
    _tenantsStream = null;
    _pendingMaintenanceCountStream = null;
  }

  void _ensureLandlordStreams(String landlordId) {
    if (_landlordId == landlordId) return;
    _landlordId = landlordId;
    final propertyService = PropertyService();
    final tenantService = TenantService();
    final maintenanceService = MaintenanceService();
    _propertiesStream = propertyService.getPropertiesByLandlord(landlordId);
    _tenantsStream = tenantService.getTenantsByLandlord(landlordId);
    _pendingMaintenanceCountStream =
        maintenanceService.getPendingMaintenanceCountByLandlord(landlordId);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    if (user == null) {
      _clearStreams();
      return Row(
        children: [
          Expanded(
            child: _StatCard(
              title: 'Properties',
              value: '0',
              icon: Icons.home_work,
              color: AppColors.primary,
              onTap: widget.onTapProperties,
            ),
          ),
          const SizedBox(width: AppSizes.paddingMedium),
          Expanded(
            child: _StatCard(
              title: 'Tenants',
              value: '0',
              icon: Icons.people,
              color: AppColors.accent,
              onTap: widget.onTapTenants,
            ),
          ),
        ],
      );
    }

    _ensureLandlordStreams(user.id);

    return StreamBuilder<List<PropertyModel>>(
      stream: _propertiesStream!,
      builder: (context, propSnap) {
        final properties = propSnap.data ?? [];

        return StreamBuilder<List<TenantModel>>(
          stream: _tenantsStream!,
          builder: (context, tenantSnap) {
            final tenants = tenantSnap.data ?? [];

            return StreamBuilder<int>(
              stream: _pendingMaintenanceCountStream!,
              builder: (context, maintenanceSnap) {
                final propertiesCount = properties.length.toString();
                final tenantsCount = tenants.length.toString();
                final maintenanceCount =
                    (maintenanceSnap.data ?? 0).toString();

                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Properties',
                            value: propertiesCount,
                            icon: Icons.home_work,
                            color: AppColors.primary,
                            onTap: widget.onTapProperties,
                          ),
                        ),
                        const SizedBox(width: AppSizes.paddingMedium),
                        Expanded(
                          child: _StatCard(
                            title: 'Tenants',
                            value: tenantsCount,
                            icon: Icons.people,
                            color: AppColors.accent,
                            onTap: widget.onTapTenants,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Payments',
                            value: null,
                            icon: Icons.payment,
                            color: AppColors.success,
                            onTap: widget.onTapPayments,
                          ),
                        ),
                        const SizedBox(width: AppSizes.paddingMedium),
                        Expanded(
                          child: _StatCard(
                            title: 'Maintenance',
                            value: maintenanceCount,
                            icon: Icons.build,
                            color: AppColors.warning,
                            onTap: widget.onTapMaintenance,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            title: 'Documents',
                            value: null,
                            icon: Icons.description_outlined,
                            color: AppColors.accent,
                            onTap: widget.onTapDocuments,
                          ),
                        ),
                        const SizedBox(width: AppSizes.paddingMedium),
                        const Expanded(child: SizedBox.shrink()),
                      ],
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

class CaretakerStatsRow extends StatefulWidget {
  final VoidCallback onTapProperties;
  final VoidCallback onTapTenants;
  final VoidCallback onTapPayments;
  final VoidCallback onTapMaintenance;
  final VoidCallback onTapDocuments;

  const CaretakerStatsRow({
    super.key,
    required this.onTapProperties,
    required this.onTapTenants,
    required this.onTapPayments,
    required this.onTapMaintenance,
    required this.onTapDocuments,
  });

  @override
  State<CaretakerStatsRow> createState() => _CaretakerStatsRowState();
}

class _CaretakerStatsRowState extends State<CaretakerStatsRow> {
  String? _userId;
  Future<CaretakerModel?>? _caretakerFuture;
  Stream<List<UserDocumentModel>>? _documentsStream;

  String? _propertyId;
  Future<PropertyModel?>? _propertyFuture;
  Stream<List<TenantModel>>? _tenantsStream;
  Stream<List<PaymentModel>>? _paymentsStream;
  Stream<int>? _pendingMaintenanceCountStream;

  void _clearAll() {
    _userId = null;
    _caretakerFuture = null;
    _documentsStream = null;
    _propertyId = null;
    _propertyFuture = null;
    _tenantsStream = null;
    _paymentsStream = null;
    _pendingMaintenanceCountStream = null;
  }

  void _ensureCaretakerFuture(String userId) {
    if (_userId == userId) return;
    _userId = userId;
    _caretakerFuture = CaretakerService().getCaretakerByUserId(userId);
    _documentsStream = UserDocumentService().getDocumentsByUser(userId);
    _propertyId = null;
    _propertyFuture = null;
    _tenantsStream = null;
    _paymentsStream = null;
    _pendingMaintenanceCountStream = null;
  }

  void _ensurePropertyStreams(String propertyId) {
    if (_propertyId == propertyId) return;
    _propertyId = propertyId;
    final propertyService = PropertyService();
    final tenantService = TenantService();
    final paymentService = PaymentService();
    final maintenanceService = MaintenanceService();
    _propertyFuture = propertyService.getPropertyById(propertyId);
    _tenantsStream = tenantService.getTenantsByProperty(propertyId);
    _paymentsStream = paymentService.getPaymentsByProperty(propertyId);
    _pendingMaintenanceCountStream =
        maintenanceService.getPendingMaintenanceCountByProperty(propertyId);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    if (user == null) {
      _clearAll();
      return Row(
        children: [
          Expanded(
            child: _StatCard(
              title: 'Property',
              value: '0',
              icon: Icons.home_work,
              color: AppColors.primary,
              onTap: widget.onTapProperties,
            ),
          ),
          const SizedBox(width: AppSizes.paddingMedium),
          Expanded(
            child: _StatCard(
              title: 'Tenants',
              value: '0',
              icon: Icons.people,
              color: AppColors.accent,
              onTap: widget.onTapTenants,
            ),
          ),
        ],
      );
    }

    _ensureCaretakerFuture(user.id);

    return FutureBuilder<CaretakerModel?>(
      future: _caretakerFuture!,
      builder: (context, caretakerSnap) {
        if (caretakerSnap.connectionState == ConnectionState.waiting &&
            !caretakerSnap.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final caretaker = caretakerSnap.data;
        if (caretaker == null || caretaker.propertyId.isEmpty) {
          return Row(
            children: [
              Expanded(
                child: _StatCard(
                  title: 'Property',
                  value: '0',
                  icon: Icons.home_work,
                  color: AppColors.primary,
                  onTap: widget.onTapProperties,
                ),
              ),
              const SizedBox(width: AppSizes.paddingMedium),
              Expanded(
                child: _StatCard(
                  title: 'Tenants',
                  value: '0',
                  icon: Icons.people,
                  color: AppColors.accent,
                  onTap: widget.onTapTenants,
                ),
              ),
            ],
          );
        }

        _ensurePropertyStreams(caretaker.propertyId);

        return FutureBuilder<PropertyModel?>(
          future: _propertyFuture!,
          builder: (context, propSnap) {
            final property = propSnap.data;
            return StreamBuilder<List<TenantModel>>(
              stream: _tenantsStream!,
              builder: (context, tenantSnap) {
                final tenants = tenantSnap.data ?? [];
                return StreamBuilder<List<PaymentModel>>(
                  stream: _paymentsStream!,
                  builder: (context, paySnap) {
                    final payments = paySnap.data ?? [];
                    return StreamBuilder<int>(
                      stream: _pendingMaintenanceCountStream!,
                      builder: (context, maintenanceSnap) {
                        final pendingMaintenanceCount =
                            maintenanceSnap.data ?? 0;
                        return StreamBuilder<List<UserDocumentModel>>(
                          stream: _documentsStream!,
                          builder: (context, docsSnap) {
                            final docs = docsSnap.data ?? [];
                            return Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StatCard(
                                        title: 'Assigned Property',
                                        value: property != null ? '1' : '0',
                                        icon: Icons.home_work,
                                        color: AppColors.primary,
                                        onTap: widget.onTapProperties,
                                      ),
                                    ),
                                    const SizedBox(width: AppSizes.paddingMedium),
                                    Expanded(
                                      child: _StatCard(
                                        title: 'Tenants',
                                        value: tenants.length.toString(),
                                        icon: Icons.people,
                                        color: AppColors.accent,
                                        onTap: widget.onTapTenants,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSizes.paddingMedium),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StatCard(
                                        title: 'Payments',
                                        value: payments.length.toString(),
                                        icon: Icons.payment,
                                        color: AppColors.success,
                                        onTap: widget.onTapPayments,
                                      ),
                                    ),
                                    const SizedBox(width: AppSizes.paddingMedium),
                                    Expanded(
                                      child: _StatCard(
                                        title: 'Maintenance',
                                        value:
                                            pendingMaintenanceCount.toString(),
                                        icon: Icons.build,
                                        color: AppColors.warning,
                                        onTap: widget.onTapMaintenance,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSizes.paddingMedium),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StatCard(
                                        title: 'Documents',
                                        value: docs.length.toString(),
                                        icon: Icons.description_outlined,
                                        color: AppColors.accent,
                                        onTap: widget.onTapDocuments,
                                      ),
                                    ),
                                    const SizedBox(width: AppSizes.paddingMedium),
                                    const Expanded(child: SizedBox()),
                                  ],
                                ),
                              ],
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TenantRequestsAndDocumentsRow extends StatelessWidget {
  final String userId;

  const _TenantRequestsAndDocumentsRow({required this.userId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TenantModel?>(
      future: TenantService().getTenantByUserId(userId),
      builder: (context, tenantSnap) {
        final tenant = tenantSnap.data;
        return Row(
          children: [
            Expanded(
              child: tenant == null
                  ? _StatCard(
                      title: 'Open Requests',
                      value: '0',
                      icon: Icons.build_circle_outlined,
                      color: AppColors.warning,
                      onTap: () => context.push('/maintenance'),
                    )
                  : StreamBuilder<int>(
                      stream: MaintenanceService()
                          .getPendingMaintenanceCountByTenant(tenant.id),
                      builder: (context, snap) {
                        final count = snap.data ?? 0;
                        return _StatCard(
                          title: 'Open Requests',
                          value: count.toString(),
                          icon: Icons.build_circle_outlined,
                          color: AppColors.warning,
                          onTap: () => context.push('/maintenance'),
                        );
                      },
                    ),
            ),
            const SizedBox(width: AppSizes.paddingMedium),
            Expanded(
              child: StreamBuilder<List<UserDocumentModel>>(
                stream: UserDocumentService().getDocumentsByUser(userId),
                builder: (context, snap) {
                  final count = snap.hasError ? 0 : (snap.data?.length ?? 0);
                  return _StatCard(
                    title: 'My Documents',
                    value: count.toString(),
                    icon: Icons.description_outlined,
                    color: AppColors.success,
                    onTap: () => context.push('/documents'),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

_TenantRentStatus _tenantRentStatusFromPayments(
  double monthlyRent,
  List<PaymentModel> payments,
) {
  DateTime? coverageEnd;

  for (final p in payments) {
    if (p.status == PaymentStatus.paid) {
      if (p.periodEnd != null) {
        if (coverageEnd == null || p.periodEnd!.isAfter(coverageEnd)) {
          coverageEnd = p.periodEnd;
        }
      }
    }
  }

  final now = DateTime.now();
  double balance = 0;
  if (coverageEnd == null || coverageEnd.isBefore(now)) {
    balance = monthlyRent;
  }

  return _TenantRentStatus(
    outstandingBalance: balance,
    nextDueDate: coverageEnd,
    rentExpiry: coverageEnd,
  );
}

class TenantRentStatusRow extends StatelessWidget {
  final VoidCallback onTapPayments;

  const TenantRentStatusRow({
    super.key,
    required this.onTapPayments,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null) {
      return Row(
        children: [
          Expanded(
            child: _StatCard(
              title: 'Outstanding Balance',
              value: '0',
              icon: Icons.account_balance_wallet_outlined,
              color: AppColors.primary,
              onTap: onTapPayments,
            ),
          ),
          const SizedBox(width: AppSizes.paddingMedium),
          Expanded(
            child: _StatCard(
              title: 'Rent Expiry',
              value: '--',
              icon: Icons.event_outlined,
              color: AppColors.accent,
              onTap: onTapPayments,
            ),
          ),
        ],
      );
    }

    final tenantService = TenantService();
    final paymentService = PaymentService();

    return StreamBuilder<TenantModel?>(
      stream: tenantService.streamActiveTenantByUserId(user.id),
      builder: (context, tenantSnap) {
        if (tenantSnap.hasError) {
          return Row(
            children: [
              Expanded(
                child: _StatCard(
                  title: 'Outstanding Balance',
                  value: '--',
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.primary,
                  onTap: onTapPayments,
                ),
              ),
              const SizedBox(width: AppSizes.paddingMedium),
              Expanded(
                child: _StatCard(
                  title: 'Rent Expiry',
                  value: '--',
                  icon: Icons.event_outlined,
                  color: AppColors.accent,
                  onTap: onTapPayments,
                ),
              ),
            ],
          );
        }

        if (tenantSnap.connectionState == ConnectionState.waiting && !tenantSnap.hasData) {
          return Row(
            children: [
              Expanded(
                child: _StatCard(
                  title: 'Outstanding Balance',
                  value: '...',
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.primary,
                  onTap: onTapPayments,
                ),
              ),
              const SizedBox(width: AppSizes.paddingMedium),
              Expanded(
                child: _StatCard(
                  title: 'Rent Expiry',
                  value: '...',
                  icon: Icons.event_outlined,
                  color: AppColors.accent,
                  onTap: onTapPayments,
                ),
              ),
            ],
          );
        }

        final tenant = tenantSnap.data;
        if (tenant == null) {
          return Row(
            children: [
              Expanded(
                child: _StatCard(
                  title: 'Outstanding Balance',
                  value: '0',
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.primary,
                  onTap: onTapPayments,
                ),
              ),
              const SizedBox(width: AppSizes.paddingMedium),
              Expanded(
                child: _StatCard(
                  title: 'Rent Expiry',
                  value: '--',
                  icon: Icons.event_outlined,
                  color: AppColors.accent,
                  onTap: onTapPayments,
                ),
              ),
            ],
          );
        }

        return StreamBuilder<List<PaymentModel>>(
          stream: paymentService.getPaymentsByTenant(tenant.id),
          builder: (context, paySnap) {
            if (paySnap.hasError) {
              return Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: 'Outstanding Balance',
                      value: '--',
                      icon: Icons.account_balance_wallet_outlined,
                      color: AppColors.primary,
                      onTap: onTapPayments,
                    ),
                  ),
                  const SizedBox(width: AppSizes.paddingMedium),
                  Expanded(
                    child: _StatCard(
                      title: 'Rent Expiry',
                      value: '--',
                      icon: Icons.event_outlined,
                      color: AppColors.accent,
                      onTap: onTapPayments,
                    ),
                  ),
                ],
              );
            }

            if (paySnap.connectionState == ConnectionState.waiting && paySnap.data == null) {
              return Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: 'Outstanding Balance',
                      value: '...',
                      icon: Icons.account_balance_wallet_outlined,
                      color: AppColors.primary,
                      onTap: onTapPayments,
                    ),
                  ),
                  const SizedBox(width: AppSizes.paddingMedium),
                  Expanded(
                    child: _StatCard(
                      title: 'Rent Expiry',
                      value: '...',
                      icon: Icons.event_outlined,
                      color: AppColors.accent,
                      onTap: onTapPayments,
                    ),
                  ),
                ],
              );
            }

            final payments = paySnap.data ?? [];
            final status = _tenantRentStatusFromPayments(tenant.monthlyRent, payments);

            String balanceText =
                status.outstandingBalance <= 0 ? '0' : status.outstandingBalance.toStringAsFixed(0);

            String expiryText = '--';
            if (status.rentExpiry != null) {
              final d = status.rentExpiry!;
              expiryText = '${d.day}/${d.month}/${d.year}';
            }

            return Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Outstanding Balance (UGX)',
                    value: balanceText,
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppColors.primary,
                    onTap: onTapPayments,
                  ),
                ),
                const SizedBox(width: AppSizes.paddingMedium),
                Expanded(
                  child: _StatCard(
                    title: 'Rent Expiry',
                    value: expiryText,
                    icon: Icons.event_outlined,
                    color: AppColors.accent,
                    onTap: onTapPayments,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TenantRentStatus {
  final double outstandingBalance;
  final DateTime? nextDueDate;
  final DateTime? rentExpiry;

  const _TenantRentStatus({
    required this.outstandingBalance,
    required this.nextDueDate,
    required this.rentExpiry,
  });
}









