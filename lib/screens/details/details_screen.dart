import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../models/property_model.dart';
import '../../models/caretaker_model.dart';
import '../../models/tenant_model.dart';
import '../../services/property_service.dart';
import '../../services/caretaker_service.dart';
import '../../services/tenant_service.dart';
import '../../utils/list_search_sort.dart';

/// Landlord-only: Details organized by categories — caretakers and tenants by property.
/// Tap a name to open full person detail (info, documents, next of kin).
class DetailsScreen extends StatefulWidget {
  const DetailsScreen({super.key});

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  CaretakerSortOption _caretakerSort = CaretakerSortOption.nameAz;
  TenantSortOption _tenantSort = TenantSortOption.nameAz;
  GenderFilter _caretakerGender = GenderFilter.all;
  GenderFilter _tenantGender = GenderFilter.all;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() => _searchQuery = _searchController.text));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final isLandlord = user?.role == UserRole.landlord;

    if (!isLandlord) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Details'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingLarge),
            child: Text(
              'Only landlords can view this section.',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
      );
    }

    final propertyService = PropertyService();
    final caretakerService = CaretakerService();
    final tenantService = TenantService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Details'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      body: StreamBuilder<List<PropertyModel>>(
        stream: propertyService.getPropertiesByLandlord(user!.id),
        builder: (context, propSnap) {
          if (propSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (propSnap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Text(
                  'Error: ${propSnap.error}',
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final properties = propSnap.data ?? [];

          return StreamBuilder<List<CaretakerModel>>(
            stream: caretakerService.getCaretakersByLandlord(user.id),
            builder: (context, careSnap) {
              final caretakersRaw = (careSnap.data ?? []).where((c) => c.leftAt == null).toList();
              final caretakers = searchAndFilterCaretakers(
                caretakersRaw,
                searchQuery: _searchQuery,
                genderFilter: _caretakerGender,
                sortOption: _caretakerSort,
              );
              final caretakersByProperty = <String, List<CaretakerModel>>{};
              for (final c in caretakers) {
                caretakersByProperty.putIfAbsent(c.propertyId, () => []).add(c);
              }

              return StreamBuilder<List<TenantModel>>(
                stream: tenantService.getTenantsByLandlord(user.id),
                builder: (context, tenantSnap) {
                  final tenantsRaw = tenantSnap.data ?? [];
                  final tenants = searchAndFilterTenants(
                    tenantsRaw,
                    searchQuery: _searchQuery,
                    genderFilter: _tenantGender,
                    sortOption: _tenantSort,
                  );
                  final tenantsByProperty = <String, List<TenantModel>>{};
                  for (final t in tenants) {
                    tenantsByProperty.putIfAbsent(t.propertyId, () => []).add(t);
                  }

                  if (properties.isEmpty && caretakersRaw.isEmpty && tenantsRaw.isEmpty) {
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(AppSizes.paddingLarge),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.info_outline, size: 64, color: AppColors.textSecondary),
                            const SizedBox(height: AppSizes.paddingMedium),
                            Text(
                              'No properties, caretakers or tenants yet.',
                              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.all(AppSizes.paddingMedium),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSizes.paddingSmall),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search caretakers and tenants...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSizes.paddingMedium),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Caretakers', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                                  DropdownButtonFormField<CaretakerSortOption>(
                                    isExpanded: true,
                                    initialValue: _caretakerSort,
                                    decoration: InputDecoration(isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
                                    items: CaretakerSortOption.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                                    onChanged: (v) { if (v != null) setState(() => _caretakerSort = v); },
                                  ),
                                  DropdownButtonFormField<GenderFilter>(
                                    isExpanded: true,
                                    initialValue: _caretakerGender,
                                    decoration: InputDecoration(isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
                                    items: GenderFilter.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                                    onChanged: (v) { if (v != null) setState(() => _caretakerGender = v); },
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Tenants', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                                  DropdownButtonFormField<TenantSortOption>(
                                    isExpanded: true,
                                    initialValue: _tenantSort,
                                    decoration: InputDecoration(isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
                                    items: TenantSortOption.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                                    onChanged: (v) { if (v != null) setState(() => _tenantSort = v); },
                                  ),
                                  DropdownButtonFormField<GenderFilter>(
                                    isExpanded: true,
                                    initialValue: _tenantGender,
                                    decoration: InputDecoration(isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
                                    items: GenderFilter.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                                    onChanged: (v) { if (v != null) setState(() => _tenantGender = v); },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'Caretakers',
                        style: AppTextStyles.heading3.copyWith(color: AppColors.primary),
                      ),
                      const SizedBox(height: AppSizes.paddingSmall),
                      ...properties.where((p) => (caretakersByProperty[p.id]?.length ?? 0) > 0).map((property) {
                        final list = caretakersByProperty[property.id] ?? [];
                        return _SectionCard(
                          title: property.name,
                          subtitle: '${list.length} caretaker(s)',
                          children: list
                              .map((c) => ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                                      child: Icon(Icons.person_outline, color: AppColors.primary),
                                    ),
                                    title: Text(c.fullName, style: AppTextStyles.bodyMedium),
                                    subtitle: Text(
                                      '${c.phoneNumber} · ${c.email}',
                                      style: AppTextStyles.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => context.push('/details/person/caretaker/${c.id}'),
                                  ))
                              .toList(),
                        );
                      }),
                      if (caretakers.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSizes.paddingMedium),
                          child: Text(
                            'No caretakers assigned.',
                            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                          ),
                        ),
                      const SizedBox(height: AppSizes.paddingMedium),
                      Text(
                        'Tenants',
                        style: AppTextStyles.heading3.copyWith(color: AppColors.accent),
                      ),
                      const SizedBox(height: AppSizes.paddingSmall),
                      ...properties.where((p) => (tenantsByProperty[p.id]?.length ?? 0) > 0).map((property) {
                        final list = tenantsByProperty[property.id] ?? [];
                        return _SectionCard(
                          title: property.name,
                          subtitle: '${list.length} tenant(s)',
                          children: list
                              .map((t) {
                                final name = t.additionalInfo?['fullName'] ?? t.tenantEmail ?? 'Tenant';
                                return ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: AppColors.accent.withValues(alpha: 0.2),
                                    child: Icon(Icons.person_outline, color: AppColors.accent),
                                  ),
                                  title: Text(name, style: AppTextStyles.bodyMedium),
                                  subtitle: Text(
                                    'Room ${t.unitNumber} · ${t.tenantEmail ?? t.additionalInfo?['email'] ?? ''}',
                                    style: AppTextStyles.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => context.push('/details/person/tenant/${t.id}'),
                                );
                              })
                              .toList(),
                        );
                      }),
                      if (tenants.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSizes.paddingLarge),
                          child: Text(
                            'No tenants.',
                            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSizes.paddingMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.paddingMedium, AppSizes.paddingMedium, AppSizes.paddingMedium, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTextStyles.heading3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ...children,
        ],
      ),
    );
  }
}
