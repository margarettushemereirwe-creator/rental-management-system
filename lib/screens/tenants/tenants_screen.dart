import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../utils/constants.dart';
import '../../utils/confirm_dialog.dart';
import '../../utils/app_bar_leading.dart';
import '../../widgets/common/app_drawer.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../models/tenant_model.dart';
import '../../services/tenant_service.dart';
import '../../services/caretaker_service.dart';

import '../../utils/list_search_sort.dart';

class TenantsScreen extends StatefulWidget {
  const TenantsScreen({super.key});

  @override
  State<TenantsScreen> createState() => _TenantsScreenState();
}

class _TenantsScreenState extends State<TenantsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  TenantSortOption _sortOption = TenantSortOption.nameAz;
  GenderFilter _genderFilter = GenderFilter.all;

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
    final isCaretaker = user?.role == UserRole.caretaker;
    final bool canAddTenant = isLandlord;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Tenants'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: const Center(child: Text('Please sign in')),
      );
    }

    final tenantService = TenantService();
    final caretakerService = CaretakerService();

    if (isCaretaker) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Tenants'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        drawer: const AppDrawer(),
        body: FutureBuilder(
          future: caretakerService.getCaretakerByUserId(user.id),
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
                    'No property assigned. Tenants will appear here once your landlord assigns you to a property.',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return StreamBuilder<List<TenantModel>>(
              stream: tenantService.getTenantsByProperty(caretaker.propertyId),
              builder: (context, snapshot) => _tenantListBuilder(
                context,
                snapshot,
                canAddTenant,
                canDeleteTenant: false,
                tenantService: tenantService,
                searchQuery: _searchQuery,
                sortOption: _sortOption,
                genderFilter: _genderFilter,
                searchController: _searchController,
                onSortChanged: (v) => setState(() => _sortOption = v),
                onGenderFilterChanged: (v) => setState(() => _genderFilter = v),
              ),
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tenants'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        actions: [
          if (canAddTenant)
            IconButton(
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: () => context.push('/tenants/add'),
            ),
        ],
      ),
      drawer: const AppDrawer(),
      body: StreamBuilder<List<TenantModel>>(
        stream: tenantService.getTenantsByLandlord(user.id),
        builder: (context, snapshot) => _tenantListBuilder(
          context,
          snapshot,
          canAddTenant,
          canDeleteTenant: isLandlord,
          tenantService: tenantService,
          searchQuery: _searchQuery,
          sortOption: _sortOption,
          genderFilter: _genderFilter,
          searchController: _searchController,
          onSortChanged: (v) => setState(() => _sortOption = v),
          onGenderFilterChanged: (v) => setState(() => _genderFilter = v),
        ),
      ),
      floatingActionButton: canAddTenant
          ? FloatingActionButton(
              onPressed: () => context.push('/tenants/add'),
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.person_add_alt_1_outlined),
            )
          : null,
    );
  }

  Widget _tenantListBuilder(
    BuildContext context,
    AsyncSnapshot<List<TenantModel>> snapshot,
    bool canAddTenant,
    {bool canDeleteTenant = false,
    TenantService? tenantService,
    String searchQuery = '',
    TenantSortOption sortOption = TenantSortOption.nameAz,
    GenderFilter genderFilter = GenderFilter.all,
    TextEditingController? searchController,
    void Function(TenantSortOption)? onSortChanged,
    void Function(GenderFilter)? onGenderFilterChanged,
    }) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
    if (snapshot.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingLarge),
          child: Text(
            'Failed to load tenants: ${snapshot.error}',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.error,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final tenants = searchAndFilterTenants(
      snapshot.data ?? [],
      searchQuery: searchQuery,
      genderFilter: genderFilter,
      sortOption: sortOption,
    );

    if (tenants.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSizes.paddingLarge),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.people_outlined,
                size: 80,
                color: AppColors.textSecondary,
              ),
              const SizedBox(height: AppSizes.paddingMedium),
              Text(
                'No tenants yet',
                style: AppTextStyles.heading3.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSizes.paddingSmall),
              Text(
                'Tenants will appear here once added',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSizes.paddingLarge),
              if (canAddTenant)
                ElevatedButton.icon(
                  onPressed: () => context.push('/tenants/add'),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Add Tenant'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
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
          padding: const EdgeInsets.fromLTRB(AppSizes.paddingMedium, AppSizes.paddingSmall, AppSizes.paddingMedium, 0),
          child: TextField(
            controller: searchController,
            decoration: InputDecoration(
              hintText: 'Search by name, email, phone, unit...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium, vertical: AppSizes.paddingSmall),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<TenantSortOption>(
                  isExpanded: true,
                  initialValue: sortOption,
                  decoration: InputDecoration(
                    labelText: 'Sort',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
                  ),
                  items: TenantSortOption.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: onSortChanged != null ? (v) { if (v != null) onSortChanged(v); } : null,
                ),
              ),
              const SizedBox(width: AppSizes.paddingSmall),
              Expanded(
                child: DropdownButtonFormField<GenderFilter>(
                  isExpanded: true,
                  initialValue: genderFilter,
                  decoration: InputDecoration(
                    labelText: 'Gender',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
                  ),
                  items: GenderFilter.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: onGenderFilterChanged != null ? (v) { if (v != null) onGenderFilterChanged(v); } : null,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
      padding: const EdgeInsets.all(AppSizes.paddingMedium),
      itemCount: tenants.length,
      separatorBuilder: (_, __) =>
          const SizedBox(height: AppSizes.paddingSmall),
      itemBuilder: (context, index) {
        final t = tenants[index];
        final displayName = t.additionalInfo != null &&
                t.additionalInfo!['fullName'] != null
            ? t.additionalInfo!['fullName'] as String
            : 'Tenant';
        return Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(
              displayName,
              style: AppTextStyles.bodyMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 4),
                Text(
                  'Unit: ${t.unitNumber}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Rent: ${t.monthlyRent.toStringAsFixed(0)} ${t.currency}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            trailing: canDeleteTenant && tenantService != null
                ? IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Remove tenant',
                    onPressed: () => _confirmDeleteTenant(context, t, tenantService),
                  )
                : const Icon(Icons.chevron_right),
            onTap: () => context.push('/details/person/tenant/${t.id}'),
          ),
        );
      },
    ),
        ),
      ],
    );
  }
}

Future<void> _confirmDeleteTenant(
  BuildContext context,
  TenantModel tenant,
  TenantService tenantService,
) async {
  final displayName = tenant.additionalInfo != null &&
          tenant.additionalInfo!['fullName'] != null
      ? tenant.additionalInfo!['fullName'] as String
      : 'Tenant';
  final confirmed = await showConfirmDialog(
    context,
    title: 'Remove tenant',
    message: 'Do you really want to remove $displayName (Unit: ${tenant.unitNumber})? The room will be marked as available and they will appear in Old documents.',
    confirmLabel: 'Remove',
    isDestructive: true,
  );
  if (!confirmed || !context.mounted) return;
  try {
    await tenantService.deactivateTenant(tenant.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tenant removed. View them in Old documents.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove tenant: $e')),
      );
    }
  }
}







