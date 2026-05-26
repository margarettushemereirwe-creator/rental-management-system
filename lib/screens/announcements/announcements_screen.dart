import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/user_model.dart';
import '../../models/maintenance_message_model.dart';
import '../../models/tenant_model.dart';
import '../../models/caretaker_model.dart';
import '../../models/property_model.dart';
import '../../services/maintenance_service.dart';
import '../../services/tenant_service.dart';
import '../../services/caretaker_service.dart';
import '../../services/property_service.dart';
import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../widgets/common/app_drawer.dart';

class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Announcements'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: const Center(child: Text('Please sign in')),
      );
    }
    final role = user.role;
    if (role == UserRole.tenant) {
      return _TenantAnnouncementsView(user: user);
    }
    if (role == UserRole.caretaker) {
      return _CaretakerAnnouncementsView(user: user);
    }
    if (role == UserRole.landlord) {
      return _LandlordAnnouncementsView(user: user);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Announcements'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: const Center(child: Text('Announcements are available for tenants, caretakers and landlords.')),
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

class _TenantAnnouncementsView extends StatefulWidget {
  final UserModel user;

  const _TenantAnnouncementsView({required this.user});

  @override
  State<_TenantAnnouncementsView> createState() => _TenantAnnouncementsViewState();
}

class _TenantAnnouncementsViewState extends State<_TenantAnnouncementsView> {
  late final Future<TenantModel?> _tenantFuture;

  @override
  void initState() {
    super.initState();
    _tenantFuture = TenantService().getTenantByUserId(widget.user.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Announcements'),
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
          final maintenanceService = MaintenanceService();
          final stream = maintenanceService.getAnnouncementsForTenant(
            tenantId: tenant.id,
            propertyId: tenant.propertyId,
          );
          return RefreshIndicator(
            onRefresh: () async {},
            child: CustomScrollView(
              slivers: [
                StreamBuilder<List<MaintenanceMessageModel>>(
                  stream: stream,
                  builder: (context, annSnap) {
                    final announcements = annSnap.data ?? [];
                    if (announcements.isEmpty) {
                      return const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(AppSizes.paddingMedium),
                          child: Card(
                            child: Padding(
                              padding: EdgeInsets.all(AppSizes.paddingMedium),
                              child: Text('No announcements yet.'),
                            ),
                          ),
                        ),
                      );
                    }
                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final a = announcements[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium, vertical: 4),
                            child: ListTile(
                              title: Text(a.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${a.authorName} (${a.authorRole}) · ${_formatDate(a.createdAt)}'),
                              isThreeLine: true,
                            ),
                          );
                        },
                        childCount: announcements.length,
                      ),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CaretakerAnnouncementsView extends StatefulWidget {
  final UserModel user;

  const _CaretakerAnnouncementsView({required this.user});

  @override
  State<_CaretakerAnnouncementsView> createState() => _CaretakerAnnouncementsViewState();
}

class _CaretakerAnnouncementsViewState extends State<_CaretakerAnnouncementsView> {
  late final Future<CaretakerModel?> _caretakerFuture;

  @override
  void initState() {
    super.initState();
    _caretakerFuture = CaretakerService().getCaretakerByUserId(widget.user.id);
  }

  @override
  Widget build(BuildContext context) {
    final caretakerService = CaretakerService();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Announcements'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        actions: [
          IconButton(
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () async {
              final c = await caretakerService.getCaretakerByUserId(widget.user.id);
              if (context.mounted && c != null && c.propertyId.isNotEmpty) {
                showCreateAnnouncementDialog(
                  context,
                  user: widget.user,
                  propertyId: c.propertyId,
                  landlordId: c.landlordId,
                  tenantIds: null,
                  isCaretaker: true,
                );
              } else if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No property assigned.')));
              }
            },
          ),
        ],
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
                child: Text('No property assigned. Announcements will appear here once assigned.'),
              ),
            );
          }
          final maintenanceService = MaintenanceService();
          final stream = maintenanceService.getAnnouncementsByProperty(caretaker.propertyId);
          return RefreshIndicator(
            onRefresh: () async {},
            child: CustomScrollView(
              slivers: [
                StreamBuilder<List<MaintenanceMessageModel>>(
                  stream: stream,
                  builder: (context, annSnap) {
                    final announcements = annSnap.data ?? [];
                    if (announcements.isEmpty) {
                      return const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium),
                          child: Card(
                            child: Padding(
                              padding: EdgeInsets.all(AppSizes.paddingMedium),
                              child: Text('No announcements.'),
                            ),
                          ),
                        ),
                      );
                    }
                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final a = announcements[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium, vertical: 4),
                            child: ListTile(
                              title: Text(a.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${a.authorName} · ${_formatDate(a.createdAt)}'),
                            ),
                          );
                        },
                        childCount: announcements.length,
                      ),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LandlordAnnouncementsView extends StatelessWidget {
  final UserModel user;

  const _LandlordAnnouncementsView({required this.user});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Announcements'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        actions: [
          IconButton(
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () => showCreateAnnouncementDialog(
              context,
              user: user,
              propertyId: null,
              landlordId: user.id,
              tenantIds: null,
              isCaretaker: false,
            ),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingMedium),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.campaign_outlined, size: 64, color: AppColors.textSecondary.withValues(alpha: 0.6)),
              const SizedBox(height: 16),
              Text(
                'Create announcements',
                style: AppTextStyles.heading3,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Use the button above to post announcements to a property. They will appear for tenants and caretakers of that property.',
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showCreateAnnouncementDialog(
  BuildContext context, {
  required UserModel user,
  required String? propertyId,
  required String? landlordId,
  List<String>? tenantIds,
  required bool isCaretaker,
}) {
  final messageController = TextEditingController();
  final maintenanceService = MaintenanceService();
  final propertyService = PropertyService();
  final tenantService = TenantService();

  if (isCaretaker && (propertyId == null || landlordId == null)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Caretaker context missing property.')));
    return;
  }

  if (!isCaretaker) {
    propertyService.getPropertiesByLandlord(user.id).first.then((properties) {
      if (!context.mounted) return;
      if (properties.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a property first.')));
        return;
      }
      showLandlordAnnouncementFlow(context, user, properties, maintenanceService, tenantService);
    });
    return;
  }

  final pId = propertyId!;
  final lId = landlordId!;
  tenantService.getTenantsByProperty(pId).first.then((tenants) {
    if (!context.mounted) return;
    String? selectedTenantId;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: const Text('New announcement'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('General (all tenants) or target one tenant.'),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedTenantId,
                    decoration: const InputDecoration(labelText: 'Target'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All tenants (general)')),
                      ...tenants.map((t) {
                        final name = t.additionalInfo?['fullName'] ?? t.tenantEmail ?? t.id;
                        return DropdownMenuItem(value: t.id, child: Text(name));
                      }),
                    ],
                    onChanged: (v) => setState(() => selectedTenantId = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: messageController,
                    decoration: const InputDecoration(labelText: 'Message'),
                    maxLines: 4,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  final msg = messageController.text.trim();
                  if (msg.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Enter a message')));
                    return;
                  }
                  try {
                    await maintenanceService.addAnnouncement(
                      propertyId: pId,
                      landlordId: lId,
                      targetTenantId: selectedTenantId,
                      authorId: user.id,
                      authorRole: 'caretaker',
                      authorName: user.fullName,
                      message: msg,
                    );
                    if (!context.mounted) return;
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Announcement posted')));
                  } catch (e) {
                    if (context.mounted && ctx.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  }
                },
                child: const Text('Post'),
              ),
            ],
          );
        },
      ),
    );
  });
}

void showLandlordAnnouncementFlow(
  BuildContext context,
  UserModel user,
  List<PropertyModel> properties,
  MaintenanceService maintenanceService,
  TenantService tenantService,
) {
  PropertyModel? selectedProperty;
  String? selectedTenantId;
  final messageController = TextEditingController();

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        return AlertDialog(
          title: const Text('New announcement'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<PropertyModel>(
                  initialValue: selectedProperty ?? (properties.isNotEmpty ? properties.first : null),
                  decoration: const InputDecoration(labelText: 'Property'),
                  items: properties.map((p) => DropdownMenuItem(value: p, child: Text(p.name))).toList(),
                  onChanged: (p) => setState(() {
                    selectedProperty = p;
                    selectedTenantId = null;
                  }),
                ),
                const SizedBox(height: 12),
                FutureBuilder<List<TenantModel>>(
                  future: (selectedProperty ?? (properties.isNotEmpty ? properties.first : null)) != null
                      ? tenantService.getTenantsByProperty((selectedProperty ?? properties.first).id).first
                      : null,
                  builder: (context, tenantSnap) {
                    final tenants = tenantSnap.data ?? [];
                    return DropdownButtonFormField<String?>(
                      initialValue: selectedTenantId,
                      decoration: const InputDecoration(labelText: 'Target (optional)'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('All tenants (general)')),
                        ...tenants.map((t) {
                          final name = t.additionalInfo?['fullName'] ?? t.tenantEmail ?? t.id;
                          return DropdownMenuItem(value: t.id, child: Text(name));
                        }),
                      ],
                      onChanged: (v) => setState(() => selectedTenantId = v),
                    );
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageController,
                  decoration: const InputDecoration(labelText: 'Message'),
                  maxLines: 4,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final prop = selectedProperty ?? properties.first;
                final msg = messageController.text.trim();
                if (msg.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Enter a message')));
                  return;
                }
                try {
                  await maintenanceService.addAnnouncement(
                    propertyId: prop.id,
                    landlordId: user.id,
                    targetTenantId: selectedTenantId,
                    authorId: user.id,
                    authorRole: 'landlord',
                    authorName: user.fullName,
                    message: msg,
                  );
                  if (!context.mounted) return;
                  if (!ctx.mounted) return;
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Announcement posted')));
                } catch (e) {
                  if (context.mounted && ctx.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                  }
                }
              },
              child: const Text('Post'),
            ),
          ],
        );
      },
    ),
  );
}
