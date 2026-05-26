import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../widgets/common/app_drawer.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../models/property_model.dart';
import '../../services/property_service.dart';
import '../../services/caretaker_service.dart';
import '../../services/property_deletion_service.dart';
import '../../utils/confirm_dialog.dart';
import 'adjust_property_rent_dialog.dart';
import 'rooms_management_screen.dart';

class PropertiesScreen extends StatelessWidget {
  const PropertiesScreen({super.key});

  static Future<void> _confirmDeleteProperty(
    BuildContext context,
    PropertyModel property,
    String landlordId,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete property?',
      message:
          'This permanently removes "${property.name}" and its rooms, payment records, '
          'and maintenance items for this property.\n\n'
          'All tenants and the caretaker (if any) will be moved to Old documents '
          'with their full details preserved (their uploaded files stay under Documents / profile).',
      confirmLabel: 'Delete property',
      isDestructive: true,
    );
    if (!ok || !context.mounted) return;

    final nav = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Deleting property…'),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      await PropertyDeletionService().deletePropertyForLandlord(
        propertyId: property.id,
        landlordId: landlordId,
      );
      if (context.mounted) {
        nav.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Property deleted. Former tenants and caretakers are in Old documents.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        nav.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete property: $e')),
        );
      }
    }
  }

  static Future<void> _changePropertyLogo(
    BuildContext context,
    PropertyModel property,
    PropertyService propertyService,
  ) async {
    final picker = ImagePicker();
    void pick(ImageSource source) async {
      Navigator.pop(context);
      final picked = await picker.pickImage(source: source, maxWidth: 800, imageQuality: 85);
      if (picked == null || !context.mounted) return;
      try {
        final ref = FirebaseStorage.instance
            .ref()
            .child('property_logos')
            .child('${property.id}-${DateTime.now().millisecondsSinceEpoch}.jpg');
        await ref.putFile(File(picked.path));
        final url = await ref.getDownloadURL();
        await propertyService.updateProperty(property.copyWith(logoUrl: url));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Logo updated')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update logo: $e')),
          );
        }
      }
    }

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo'),
              onTap: () => pick(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => pick(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final role = user?.role ?? UserRole.landlord;
    final bool isLandlord = role == UserRole.landlord;
    final bool isCaretaker = role == UserRole.caretaker;
    final bool canCreateProperty = isLandlord;

    final propertyService = PropertyService();
    final caretakerService = CaretakerService();

    return Scaffold(
      appBar: AppBar(
        title: Text(isCaretaker ? 'My Property' : 'Properties'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        actions: [
          if (canCreateProperty)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => context.push('/properties/add'),
            ),
        ],
      ),
      drawer: const AppDrawer(),
      body: user == null
          ? const Center(child: CircularProgressIndicator())
          : isCaretaker
              ? FutureBuilder(
                  future: caretakerService.getCaretakerByUserId(user.id),
                  builder: (context, caretakerSnap) {
                    if (!caretakerSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final caretaker = caretakerSnap.data;
                    if (caretaker == null ||
                        caretaker.propertyId.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSizes.paddingLarge),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.home_work_outlined,
                                size: 80,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(height: AppSizes.paddingMedium),
                              Text(
                                'No property assigned',
                                style: AppTextStyles.heading3.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSizes.paddingSmall),
                              Text(
                                'Contact your landlord to be assigned to a property.',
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
                    return FutureBuilder<PropertyModel?>(
                      future: propertyService.getPropertyById(caretaker.propertyId),
                      builder: (context, propSnap) {
                        if (!propSnap.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final property = propSnap.data;
                        if (property == null) {
                          return const Center(
                            child: Text('Property not found'),
                          );
                        }
                        return _PropertyList(
                          properties: [property],
                          canManageRooms: false,
                          onChangeLogo: null,
                        );
                      },
                    );
                  },
                )
              : isLandlord
                  ? StreamBuilder<List<PropertyModel>>(
                      stream: propertyService.getPropertiesByLandlord(user.id),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSizes.paddingLarge),
                              child: Text(
                                'Failed to load properties: ${snapshot.error}',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.error,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }
                        final properties = snapshot.data ?? [];
                        if (properties.isEmpty) {
                          return ListView(
                            padding: const EdgeInsets.all(AppSizes.paddingMedium),
                            children: [
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.home_work_outlined,
                                      size: 80,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(height: AppSizes.paddingMedium),
                                    Text(
                                      'No properties yet',
                                      style: AppTextStyles.heading3.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: AppSizes.paddingSmall),
                                    Text(
                                      'Add your first property to get started',
                                      style: AppTextStyles.bodyMedium.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: AppSizes.paddingLarge),
                                    ElevatedButton.icon(
                                      onPressed: () => context.push('/properties/add'),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Add Property'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSizes.paddingLarge,
                                          vertical: AppSizes.paddingMedium,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }
                        return _PropertyList(
                          properties: properties,
                          canManageRooms: true,
                          onChangeLogo: (property) => _changePropertyLogo(context, property, propertyService),
                          onDeleteProperty: (property) =>
                              _confirmDeleteProperty(context, property, user.id),
                          onAdjustRent: user != null
                              ? (property) => showAdjustPropertyRentDialog(
                                    context,
                                    property: property,
                                    landlord: user,
                                  )
                              : null,
                        );
                      },
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSizes.paddingLarge),
                        child: Text(
                          'Properties are managed by your landlord.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
      floatingActionButton: canCreateProperty
          ? FloatingActionButton(
              onPressed: () => context.push('/properties/add'),
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

class _PropertyList extends StatelessWidget {
  final List<PropertyModel> properties;
  final bool canManageRooms;
  final void Function(PropertyModel property)? onChangeLogo;
  final void Function(PropertyModel property)? onDeleteProperty;
  final void Function(PropertyModel property)? onAdjustRent;

  const _PropertyList({
    required this.properties,
    required this.canManageRooms,
    this.onChangeLogo,
    this.onDeleteProperty,
    this.onAdjustRent,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSizes.paddingMedium),
      itemCount: properties.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSizes.paddingSmall),
      itemBuilder: (context, index) {
        final property = properties[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PropertyLogo(
                      property: property,
                      onChangeLogo: canManageRooms ? onChangeLogo : null,
                    ),
                    const SizedBox(width: AppSizes.paddingMedium),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            property.name,
                            style: AppTextStyles.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            property.location,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${property.type.displayName} • ${property.numberOfUnits} units • ${property.rentAmount.toStringAsFixed(0)} ${property.currency}/month',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 4,
                  runSpacing: 0,
                  children: [
                    if (canManageRooms && onChangeLogo != null)
                      IconButton(
                        icon: const Icon(Icons.image_outlined),
                        tooltip: 'Change logo',
                        onPressed: () => onChangeLogo!(property),
                      ),
                    IconButton(
                      icon: const Icon(Icons.meeting_room_outlined),
                      tooltip: canManageRooms ? 'Manage Rooms' : 'View Rooms',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RoomsManagementScreen(
                              property: property,
                            ),
                          ),
                        );
                      },
                    ),
                    if (canManageRooms && onAdjustRent != null)
                      IconButton(
                        icon: const Icon(Icons.currency_exchange),
                        tooltip: 'Adjust rent',
                        onPressed: () => onAdjustRent!(property),
                      ),
                    if (canManageRooms && onDeleteProperty != null)
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Delete property',
                        color: AppColors.error,
                        onPressed: () => onDeleteProperty!(property),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PropertyLogo extends StatelessWidget {
  final PropertyModel property;
  final void Function(PropertyModel property)? onChangeLogo;

  const _PropertyLogo({required this.property, this.onChangeLogo});

  @override
  Widget build(BuildContext context) {
    final child = CircleAvatar(
      radius: 28,
      backgroundColor: AppColors.primary.withValues(alpha: 0.2),
      backgroundImage: property.logoUrl != null && property.logoUrl!.isNotEmpty
          ? NetworkImage(property.logoUrl!)
          : null,
      child: property.logoUrl == null || property.logoUrl!.isEmpty
          ? Icon(Icons.business, color: AppColors.primary)
          : null,
    );
    if (onChangeLogo != null) {
      return GestureDetector(
        onTap: () => onChangeLogo!(property),
        child: child,
      );
    }
    return child;
  }
}









