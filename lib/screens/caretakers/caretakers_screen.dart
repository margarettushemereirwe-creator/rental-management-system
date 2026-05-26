import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../utils/constants.dart';
import '../../utils/confirm_dialog.dart';
import '../../utils/app_bar_leading.dart';
import '../../utils/list_search_sort.dart';
import '../../widgets/common/app_drawer.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../models/caretaker_model.dart';
import '../../services/caretaker_service.dart';

class CaretakersScreen extends StatefulWidget {
  const CaretakersScreen({super.key});

  @override
  State<CaretakersScreen> createState() => _CaretakersScreenState();
}

class _CaretakersScreenState extends State<CaretakersScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  CaretakerSortOption _sortOption = CaretakerSortOption.nameAz;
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

    if (user == null || user.role != UserRole.landlord) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Caretakers'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingLarge),
            child: Text(
              'Only landlords can manage caretakers.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final caretakerService = CaretakerService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Caretakers'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => context.push('/caretakers/add'),
        child: const Icon(Icons.person_add_alt_1_outlined),
      ),
      body: StreamBuilder<List<CaretakerModel>>(
        stream: caretakerService.getCaretakersByLandlord(user.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Text(
                  'Failed to load caretakers: ${snapshot.error}',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.error,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final caretakers = searchAndFilterCaretakers(
            (snapshot.data ?? []).where((c) => c.leftAt == null).toList(),
            searchQuery: _searchQuery,
            genderFilter: _genderFilter,
            sortOption: _sortOption,
          );

          if (caretakers.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 80,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text(
                      'No caretakers yet',
                      style: AppTextStyles.heading3.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSizes.paddingSmall),
                    Text(
                      'Add a caretaker and assign them to a property.',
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
                padding: const EdgeInsets.fromLTRB(AppSizes.paddingMedium, AppSizes.paddingSmall, AppSizes.paddingMedium, 0),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name, email, phone...',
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
                      child: DropdownButtonFormField<CaretakerSortOption>(
                        isExpanded: true,
                        initialValue: _sortOption,
                        decoration: InputDecoration(
                          labelText: 'Sort',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
                        ),
                        items: CaretakerSortOption.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) { if (v != null) setState(() => _sortOption = v); },
                      ),
                    ),
                    const SizedBox(width: AppSizes.paddingSmall),
                    Expanded(
                      child: DropdownButtonFormField<GenderFilter>(
                        isExpanded: true,
                        initialValue: _genderFilter,
                        decoration: InputDecoration(
                          labelText: 'Gender',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.borderRadiusSmall)),
                        ),
                        items: GenderFilter.values.map((o) => DropdownMenuItem(value: o, child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) { if (v != null) setState(() => _genderFilter = v); },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
            padding: const EdgeInsets.all(AppSizes.paddingMedium),
            itemCount: caretakers.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: AppSizes.paddingSmall),
            itemBuilder: (context, index) {
              final c = caretakers[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(
                    c.fullName,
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
                        c.phoneNumber,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        c.email,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Remove caretaker',
                    onPressed: () => _confirmDeleteCaretaker(context, c, caretakerService),
                  ),
                ),
              );
            },
          ),
        ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> _confirmDeleteCaretaker(
  BuildContext context,
  CaretakerModel caretaker,
  CaretakerService caretakerService,
) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Remove caretaker',
    message: 'Do you really want to remove ${caretaker.fullName}? They will be moved to Old documents and no longer have access to the assigned property.',
    confirmLabel: 'Remove',
    isDestructive: true,
  );
  if (!confirmed || !context.mounted) return;
  try {
    await caretakerService.endCaretakerAssignment(caretaker.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Caretaker removed. View them in Old documents.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove caretaker: $e')),
      );
    }
  }
}

