import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/user_model.dart';
import '../../models/maintenance_model.dart';
import '../../models/maintenance_message_model.dart';
import '../../models/tenant_model.dart';
import '../../models/caretaker_model.dart';
import '../../services/maintenance_service.dart';
import '../../services/tenant_service.dart';
import '../../services/caretaker_service.dart';
import '../../services/property_service.dart';
import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../widgets/common/app_drawer.dart';

class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Maintenance'), backgroundColor: AppColors.primary, foregroundColor: Colors.white, leading: buildBackLeading(context)),
        body: const Center(child: Text('Please sign in')),
      );
    }
    final role = user.role;
    if (role == UserRole.tenant) {
      return _TenantMaintenanceView(user: user);
    }
    if (role == UserRole.caretaker) {
      return _CaretakerMaintenanceView(user: user);
    }
    if (role == UserRole.landlord) {
      return _LandlordMaintenanceView(user: user);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Maintenance'), backgroundColor: AppColors.primary, foregroundColor: Colors.white, leading: buildBackLeading(context)),
      drawer: const AppDrawer(),
      body: const Center(child: Text('Maintenance is available for tenants, caretakers and landlords.')),
    );
  }
}

class _TenantMaintenanceView extends StatefulWidget {
  final UserModel user;

  const _TenantMaintenanceView({required this.user});

  @override
  State<_TenantMaintenanceView> createState() => _TenantMaintenanceViewState();
}

class _TenantMaintenanceViewState extends State<_TenantMaintenanceView> {
  late final Future<TenantModel?> _tenantFuture;

  @override
  void initState() {
    super.initState();
    _tenantFuture = TenantService().getTenantByUserId(widget.user.id);
  }

  @override
  Widget build(BuildContext context) {
    final tenantService = TenantService();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintenance'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: FutureBuilder<TenantModel?>(
        future: _tenantFuture,
        builder: (context, tenantSnap) {
          if (tenantSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final tenant = tenantSnap.data;
          if (tenant == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingMedium),
                child: Text(
                  'No tenant profile linked. Contact your landlord.',
                  style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return _TenantMaintenanceBody(tenant: tenant, user: widget.user);
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final tenant = await tenantService.getTenantByUserId(widget.user.id);
          if (context.mounted && tenant != null) {
            _showCreateRequestDialog(context, tenant, widget.user);
          } else if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('No tenant profile found.')),
            );
          }
        },
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _TenantMaintenanceBody extends StatefulWidget {
  final TenantModel tenant;
  final UserModel user;

  const _TenantMaintenanceBody({required this.tenant, required this.user});

  @override
  State<_TenantMaintenanceBody> createState() => _TenantMaintenanceBodyState();
}

class _TenantMaintenanceBodyState extends State<_TenantMaintenanceBody> {
  late final Stream<List<MaintenanceModel>> _requestsStream;

  @override
  void initState() {
    super.initState();
    _requestsStream = MaintenanceService().getMaintenanceByTenant(widget.tenant.id);
  }

  @override
  Widget build(BuildContext context) {
    final tenant = widget.tenant;
    final user = widget.user;
    return RefreshIndicator(
      onRefresh: () async {},
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.paddingMedium),
              child: Text('My requests', style: AppTextStyles.heading3),
            ),
          ),
          StreamBuilder<List<MaintenanceModel>>(
            stream: _requestsStream,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.paddingMedium),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSizes.paddingMedium),
                        child: Column(
                          children: [
                            Icon(Icons.build_outlined, size: 48, color: AppColors.textSecondary),
                            const SizedBox(height: 8),
                            Text('No maintenance requests', style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textSecondary)),
                            const SizedBox(height: 4),
                            Text('Tap + to create one', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final req = list[index];
                    return _MaintenanceRequestCard(
                      req: req,
                      onTap: () => _showRequestDetail(
                        context,
                        req,
                        tenant: tenant,
                        canRespond: false,
                        user: user,
                        authorName: user.fullName,
                        authorRole: 'tenant',
                        landlordId: tenant.landlordId,
                      ),
                      onTapWithInfo: (reporterName, propertyName) => _showRequestDetail(
                        context,
                        req,
                        tenant: tenant,
                        canRespond: false,
                        user: user,
                        authorName: user.fullName,
                        authorRole: 'tenant',
                        landlordId: tenant.landlordId,
                        reporterName: reporterName,
                        propertyName: propertyName,
                      ),
                    );
                  },
                  childCount: list.length,
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}

class _CaretakerMaintenanceView extends StatefulWidget {
  final UserModel user;

  const _CaretakerMaintenanceView({required this.user});

  @override
  State<_CaretakerMaintenanceView> createState() => _CaretakerMaintenanceViewState();
}

class _CaretakerMaintenanceViewState extends State<_CaretakerMaintenanceView> {
  late final Future<CaretakerModel?> _caretakerFuture;

  @override
  void initState() {
    super.initState();
    _caretakerFuture = CaretakerService().getCaretakerByUserId(widget.user.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintenance'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: FutureBuilder<CaretakerModel?>(
        future: _caretakerFuture,
        builder: (context, caretakerSnap) {
          if (caretakerSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final caretaker = caretakerSnap.data;
          if (caretaker == null || caretaker.propertyId.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSizes.paddingMedium),
                child: Text('No property assigned. Maintenance will appear here once assigned.'),
              ),
            );
          }
          return _CaretakerMaintenanceBody(caretaker: caretaker, user: widget.user);
        },
      ),
    );
  }
}

class _CaretakerMaintenanceBody extends StatefulWidget {
  final CaretakerModel caretaker;
  final UserModel user;

  const _CaretakerMaintenanceBody({required this.caretaker, required this.user});

  @override
  State<_CaretakerMaintenanceBody> createState() => _CaretakerMaintenanceBodyState();
}

class _CaretakerMaintenanceBodyState extends State<_CaretakerMaintenanceBody> {
  late final Stream<List<MaintenanceModel>> _requestsStream;

  @override
  void initState() {
    super.initState();
    _requestsStream = MaintenanceService().getMaintenanceByProperty(widget.caretaker.propertyId);
  }

  @override
  Widget build(BuildContext context) {
    final caretaker = widget.caretaker;
    final user = widget.user;
    return RefreshIndicator(
      onRefresh: () async {},
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.paddingMedium),
              child: Text('Requests', style: AppTextStyles.heading3),
            ),
          ),
          StreamBuilder<List<MaintenanceModel>>(
            stream: _requestsStream,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.paddingMedium),
                    child: Card(child: Padding(padding: const EdgeInsets.all(AppSizes.paddingMedium), child: Text('No requests for this property.'))),
                  ),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final req = list[index];
                    return _MaintenanceRequestCard(
                      req: req,
                      onTap: () => _showRequestDetail(
                        context,
                        req,
                        canRespond: true,
                        user: user,
                        authorName: user.fullName,
                        authorRole: 'caretaker',
                        landlordId: caretaker.landlordId,
                      ),
                      onTapWithInfo: (reporterName, propertyName) => _showRequestDetail(
                        context,
                        req,
                        canRespond: true,
                        user: user,
                        authorName: user.fullName,
                        authorRole: 'caretaker',
                        landlordId: caretaker.landlordId,
                        reporterName: reporterName,
                        propertyName: propertyName,
                      ),
                    );
                  },
                  childCount: list.length,
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}

class _LandlordMaintenanceView extends StatefulWidget {
  final UserModel user;

  const _LandlordMaintenanceView({required this.user});

  @override
  State<_LandlordMaintenanceView> createState() => _LandlordMaintenanceViewState();
}

class _LandlordMaintenanceViewState extends State<_LandlordMaintenanceView> {
  late final Stream<List<MaintenanceModel>> _maintenanceStream;

  @override
  void initState() {
    super.initState();
    _maintenanceStream = MaintenanceService().getMaintenanceByLandlord(widget.user.id);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintenance'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: RefreshIndicator(
        onRefresh: () async {},
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingMedium),
                child: Text('All requests', style: AppTextStyles.heading3),
              ),
            ),
            StreamBuilder<List<MaintenanceModel>>(
              stream: _maintenanceStream,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
                }
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSizes.paddingMedium),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSizes.paddingMedium),
                          child: Column(
                            children: [
                              Icon(Icons.build_outlined, size: 48, color: AppColors.textSecondary),
                              const SizedBox(height: 8),
                              Text('No maintenance requests yet', style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final req = list[index];
                      return _MaintenanceRequestCard(
                        req: req,
                        onTap: () => _showRequestDetail(
                          context,
                          req,
                          canRespond: true,
                          user: user,
                          authorName: user.fullName,
                          authorRole: 'landlord',
                          landlordId: user.id,
                        ),
                        onTapWithInfo: (reporterName, propertyName) => _showRequestDetail(
                          context,
                          req,
                          canRespond: true,
                          user: user,
                          authorName: user.fullName,
                          authorRole: 'landlord',
                          landlordId: user.id,
                          reporterName: reporterName,
                          propertyName: propertyName,
                        ),
                      );
                    },
                    childCount: list.length,
                  ),
                );
              },
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime d) {
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    return 'Today ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
  return '${d.day}/${d.month}/${d.year}';
}

Future<({String reporterName, String propertyName})> _resolveRequestInfo(MaintenanceModel req) async {
  final tenantService = TenantService();
  final propertyService = PropertyService();
  final tenant = req.tenantId != null && req.tenantId!.isNotEmpty
      ? await tenantService.getTenantById(req.tenantId!)
      : null;
  final property = await propertyService.getPropertyById(req.propertyId);
  final reporterName = tenant != null
      ? (tenant.additionalInfo?['fullName']?.toString() ?? tenant.tenantEmail ?? 'Unknown')
      : 'Unknown';
  final propertyName = property?.name ?? '—';
  return (reporterName: reporterName, propertyName: propertyName);
}

class _MaintenanceRequestCard extends StatelessWidget {
  final MaintenanceModel req;
  final VoidCallback onTap;
  final void Function(String reporterName, String propertyName) onTapWithInfo;

  const _MaintenanceRequestCard({
    required this.req,
    required this.onTap,
    required this.onTapWithInfo,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({String reporterName, String propertyName})>(
      future: _resolveRequestInfo(req),
      builder: (context, snap) {
        final room = req.unitNumber ?? '—';
        final info = snap.data;
        final subtitle = info != null
            ? '${info.reporterName} · ${info.propertyName} · Room $room · ${req.status} · ${_formatDate(req.reportedDate)}'
            : '${req.status} · ${_formatDate(req.reportedDate)}';
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium, vertical: 4),
          child: ListTile(
            title: Text(req.title),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              if (info != null) {
                onTapWithInfo(info.reporterName, info.propertyName);
              } else {
                onTap();
              }
            },
          ),
        );
      },
    );
  }
}

void _showCreateRequestDialog(BuildContext context, TenantModel tenant, UserModel user) {
  final titleController = TextEditingController();
  final descController = TextEditingController();
  MaintenancePriority priority = MaintenancePriority.medium;
  final maintenanceService = MaintenanceService();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingMedium),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('New maintenance request', style: AppTextStyles.heading3),
              const SizedBox(height: 16),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Leaking tap in kitchen'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: 'Description'),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MaintenancePriority>(
                initialValue: priority,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: MaintenancePriority.values
                    .map((p) => DropdownMenuItem(value: p, child: Text(p.toString())))
                    .toList(),
                onChanged: (v) => priority = v ?? MaintenancePriority.medium,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () async {
                  final title = titleController.text.trim();
                  final desc = descController.text.trim();
                  if (title.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Enter a title')));
                    return;
                  }
                  try {
                    final now = DateTime.now();
                    final model = MaintenanceModel(
                      id: '',
                      propertyId: tenant.propertyId,
                      landlordId: tenant.landlordId,
                      tenantId: tenant.id,
                      unitNumber: tenant.unitNumber.isNotEmpty ? tenant.unitNumber : null,
                      reportedBy: user.id,
                      title: title,
                      description: desc,
                      priority: priority,
                      status: MaintenanceStatus.pending,
                      reportedDate: now,
                      createdAt: now,
                    );
                    await maintenanceService.createMaintenance(model);
                    if (!context.mounted) return;
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request submitted')));
                  } catch (e) {
                    if (context.mounted && ctx.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  }
                },
                child: const Text('Submit'),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    ),
  );
}

void _showRequestDetail(
  BuildContext context,
  MaintenanceModel req, {
  TenantModel? tenant,
  required bool canRespond,
  required UserModel user,
  required String authorName,
  required String authorRole,
  required String landlordId,
  String? reporterName,
  String? propertyName,
}) {
  final maintenanceService = MaintenanceService();
  final responseController = TextEditingController();
  final room = req.unitNumber ?? '—';

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.95,
      minChildSize: 0.3,
      expand: false,
      builder: (ctx, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSizes.paddingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (reporterName != null && propertyName != null) ...[
                  Text(
                    'Reported by: $reporterName · $propertyName · Room $room',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(req.title, style: AppTextStyles.heading3),
                const SizedBox(height: 4),
                Text(req.description, style: AppTextStyles.bodyMedium),
                const SizedBox(height: 4),
                Text('${req.priority} · ${req.status} · ${_formatDate(req.reportedDate)}', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                if (canRespond &&
                    req.status != MaintenanceStatus.resolved &&
                    req.status != MaintenanceStatus.cancelled) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        try {
                          await maintenanceService.resolveMaintenance(req.id);
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Marked as done')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error: $e')),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Mark as done'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium),
            child: Text('Feedback', style: AppTextStyles.heading3),
          ),
          Expanded(
            child: StreamBuilder<List<MaintenanceMessageModel>>(
              stream: maintenanceService.getMessagesByRequest(req.id),
              builder: (context, msgSnap) {
                final messages = msgSnap.data ?? [];
                if (messages.isEmpty) {
                  return const Center(child: Text('No feedback yet'));
                }
                return ListView.builder(
                  controller: scrollController,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final m = messages[index];
                    return ListTile(
                      title: Text(m.message),
                      subtitle: Text('${m.authorName} (${m.authorRole}) · ${_formatDate(m.createdAt)}'),
                    );
                  },
                );
              },
            ),
          ),
          if (canRespond) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSizes.paddingMedium),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: responseController,
                      decoration: const InputDecoration(hintText: 'Add feedback...'),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send),
                    onPressed: () async {
                      final text = responseController.text.trim();
                      if (text.isEmpty) return;
                      try {
                        await maintenanceService.addResponse(
                          requestId: req.id,
                          propertyId: req.propertyId,
                          landlordId: landlordId,
                          authorId: user.id,
                          authorRole: authorRole,
                          authorName: authorName,
                          message: text,
                        );
                        responseController.clear();
                        if (context.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Sent')));
                      } catch (e) {
                        if (context.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Error: $e')));
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
