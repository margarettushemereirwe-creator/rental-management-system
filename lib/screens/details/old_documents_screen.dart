import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../models/caretaker_model.dart';
import '../../models/tenant_model.dart';
import '../../services/caretaker_service.dart';
import '../../services/tenant_service.dart';
import '../../utils/list_search_sort.dart';

/// Landlord-only: Records of previous tenants and caretakers with joining and leaving dates.
class OldDocumentsScreen extends StatefulWidget {
  const OldDocumentsScreen({super.key});

  @override
  State<OldDocumentsScreen> createState() => _OldDocumentsScreenState();
}

class _OldDocumentsScreenState extends State<OldDocumentsScreen> {
  final _searchTenantsController = TextEditingController();
  final _searchCaretakersController = TextEditingController();
  String _searchTenants = '';
  String _searchCaretakers = '';
  TenantSortOption _tenantSort = TenantSortOption.timeOldest;
  CaretakerSortOption _caretakerSort = CaretakerSortOption.timeOldest;
  GenderFilter _tenantGender = GenderFilter.all;
  GenderFilter _caretakerGender = GenderFilter.all;

  @override
  void initState() {
    super.initState();
    _searchTenantsController.addListener(() => setState(() => _searchTenants = _searchTenantsController.text));
    _searchCaretakersController.addListener(() => setState(() => _searchCaretakers = _searchCaretakersController.text));
  }

  @override
  void dispose() {
    _searchTenantsController.dispose();
    _searchCaretakersController.dispose();
    super.dispose();
  }

  static String _formatDate(DateTime? d) {
    if (d == null) return '—';
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final isLandlord = user?.role == UserRole.landlord;

    if (!isLandlord) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Old documents'),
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

    final caretakerService = CaretakerService();
    final tenantService = TenantService();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Old documents'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Former tenants'),
              Tab(text: 'Former caretakers'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _FormerTenantsTab(
              landlordId: user!.id,
              tenantService: tenantService,
              formatDate: _formatDate,
              searchQuery: _searchTenants,
              searchController: _searchTenantsController,
              sortOption: _tenantSort,
              genderFilter: _tenantGender,
              onSortChanged: (v) => setState(() => _tenantSort = v),
              onGenderFilterChanged: (v) => setState(() => _tenantGender = v),
            ),
            _FormerCaretakersTab(
              landlordId: user.id,
              caretakerService: caretakerService,
              formatDate: _formatDate,
              searchQuery: _searchCaretakers,
              searchController: _searchCaretakersController,
              sortOption: _caretakerSort,
              genderFilter: _caretakerGender,
              onSortChanged: (v) => setState(() => _caretakerSort = v),
              onGenderFilterChanged: (v) => setState(() => _caretakerGender = v),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormerTenantsTab extends StatelessWidget {
  final String landlordId;
  final TenantService tenantService;
  final String Function(DateTime?) formatDate;
  final String searchQuery;
  final TextEditingController? searchController;
  final TenantSortOption sortOption;
  final GenderFilter genderFilter;
  final void Function(TenantSortOption)? onSortChanged;
  final void Function(GenderFilter)? onGenderFilterChanged;

  const _FormerTenantsTab({
    required this.landlordId,
    required this.tenantService,
    required this.formatDate,
    this.searchQuery = '',
    this.searchController,
    this.sortOption = TenantSortOption.timeOldest,
    this.genderFilter = GenderFilter.all,
    this.onSortChanged,
    this.onGenderFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<TenantModel>>(
      stream: tenantService.getTenantsByLandlordAll(landlordId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data ?? [];
        final formerRaw = all.where((t) => t.status != TenantStatus.active || t.moveOutDate != null).toList();
        final former = searchAndFilterTenants(
          formerRaw,
          searchQuery: searchQuery,
          genderFilter: genderFilter,
          sortOption: sortOption,
        );

        if (former.isEmpty) {
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.paddingLarge),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history, size: 64, color: AppColors.textSecondary),
                  const SizedBox(height: AppSizes.paddingMedium),
                  Text(
                    'No former tenants yet.',
                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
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
            if (searchController != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSizes.paddingMedium, AppSizes.paddingSmall, AppSizes.paddingMedium, 0),
                child: TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name, email, phone...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
            if (onSortChanged != null && onGenderFilterChanged != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium, vertical: AppSizes.paddingSmall),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<TenantSortOption>(
                        isExpanded: true,
                        initialValue: sortOption,
                        decoration: InputDecoration(labelText: 'Sort', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall))),
                        items: TenantSortOption.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) { if (v != null) onSortChanged?.call(v); },
                      ),
                    ),
                    const SizedBox(width: AppSizes.paddingSmall),
                    Expanded(
                      child: DropdownButtonFormField<GenderFilter>(
                        isExpanded: true,
                        initialValue: genderFilter,
                        decoration: InputDecoration(labelText: 'Gender', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall))),
                        items: GenderFilter.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) { if (v != null) onGenderFilterChanged?.call(v); },
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(AppSizes.paddingMedium),
                itemCount: former.length,
                itemBuilder: (context, index) {
                  final t = former[index];
                  final name = t.additionalInfo?['fullName'] ?? t.tenantEmail ?? 'Tenant';
                  return Card(
                    margin: const EdgeInsets.only(bottom: AppSizes.paddingSmall),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.accent.withValues(alpha: 0.2),
                        child: Icon(Icons.person_outline, color: AppColors.accent),
                      ),
                      title: Text(
                        name,
                        style: AppTextStyles.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          'Joined ${formatDate(t.moveInDate)} · Left ${formatDate(t.moveOutDate)}',
                          if (t.archivedPropertyName != null &&
                              t.archivedPropertyName!.trim().isNotEmpty)
                            'Property (removed): ${t.archivedPropertyName}',
                        ].join('\n'),
                        style: AppTextStyles.bodySmall,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/details/person/tenant/${t.id}'),
                    ),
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

class _FormerCaretakersTab extends StatelessWidget {
  final String landlordId;
  final CaretakerService caretakerService;
  final String Function(DateTime?) formatDate;
  final String searchQuery;
  final TextEditingController? searchController;
  final CaretakerSortOption sortOption;
  final GenderFilter genderFilter;
  final void Function(CaretakerSortOption)? onSortChanged;
  final void Function(GenderFilter)? onGenderFilterChanged;

  const _FormerCaretakersTab({
    required this.landlordId,
    required this.caretakerService,
    required this.formatDate,
    this.searchQuery = '',
    this.searchController,
    this.sortOption = CaretakerSortOption.timeOldest,
    this.genderFilter = GenderFilter.all,
    this.onSortChanged,
    this.onGenderFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CaretakerModel>>(
      stream: caretakerService.getCaretakersByLandlord(landlordId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final formerRaw = (snap.data ?? []).where((c) => c.leftAt != null).toList();
        final former = searchAndFilterCaretakers(
          formerRaw,
          searchQuery: searchQuery,
          genderFilter: genderFilter,
          sortOption: sortOption,
        );

        if (former.isEmpty) {
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.paddingLarge),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history, size: 64, color: AppColors.textSecondary),
                  const SizedBox(height: AppSizes.paddingMedium),
                  Text(
                    'No former caretakers yet.',
                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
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
            if (searchController != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSizes.paddingMedium, AppSizes.paddingSmall, AppSizes.paddingMedium, 0),
                child: TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name, email, phone...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
            if (onSortChanged != null && onGenderFilterChanged != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingMedium, vertical: AppSizes.paddingSmall),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<CaretakerSortOption>(
                        isExpanded: true,
                        initialValue: sortOption,
                        decoration: InputDecoration(labelText: 'Sort', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall))),
                        items: CaretakerSortOption.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) { if (v != null) onSortChanged?.call(v); },
                      ),
                    ),
                    const SizedBox(width: AppSizes.paddingSmall),
                    Expanded(
                      child: DropdownButtonFormField<GenderFilter>(
                        isExpanded: true,
                        initialValue: genderFilter,
                        decoration: InputDecoration(labelText: 'Gender', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall))),
                        items: GenderFilter.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) { if (v != null) onGenderFilterChanged?.call(v); },
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
          padding: const EdgeInsets.all(AppSizes.paddingMedium),
          itemCount: former.length,
          itemBuilder: (context, index) {
            final c = former[index];
            return Card(
              margin: const EdgeInsets.only(bottom: AppSizes.paddingSmall),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                  child: Icon(Icons.person_outline, color: AppColors.primary),
                ),
                title: Text(
                  c.fullName,
                  style: AppTextStyles.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    'Joined ${formatDate(c.createdAt)} · Left ${formatDate(c.leftAt)}',
                    if (c.archivedPropertyName != null &&
                        c.archivedPropertyName!.trim().isNotEmpty)
                      'Property (removed): ${c.archivedPropertyName}',
                  ].join('\n'),
                  style: AppTextStyles.bodySmall,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/details/person/caretaker/${c.id}'),
              ),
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
