import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/property_model.dart';
import 'maintenance_service.dart';
import 'property_service.dart';
import 'tenant_service.dart';

/// Updates property default rent, syncs active tenants' [TenantModel.monthlyRent],
/// and posts a property-wide announcement for tenants and the caretaker.
class PropertyRentService {
  PropertyRentService({
    PropertyService? propertyService,
    TenantService? tenantService,
    MaintenanceService? maintenanceService,
    FirebaseFirestore? firestore,
  })  : _propertyService = propertyService ?? PropertyService(),
        _tenantService = tenantService ?? TenantService(),
        _maintenanceService = maintenanceService ?? MaintenanceService(),
        _firestore = firestore ?? FirebaseFirestore.instance;

  final PropertyService _propertyService;
  final TenantService _tenantService;
  final MaintenanceService _maintenanceService;
  final FirebaseFirestore _firestore;

  /// [landlordUserId] must own the property. Compares to latest [rentAmount] in Firestore.
  Future<void> applyRentChange({
    required PropertyModel property,
    required double newRentAmount,
    required String landlordUserId,
    required String landlordDisplayName,
  }) async {
    if (newRentAmount < 0) {
      throw 'Rent amount cannot be negative.';
    }

    final fresh = await _propertyService.getPropertyById(property.id);
    if (fresh == null) {
      throw 'Property not found.';
    }
    if (fresh.landlordId != landlordUserId) {
      throw 'You do not manage this property.';
    }

    final oldRent = fresh.rentAmount;
    if ((oldRent - newRentAmount).abs() < 0.01) {
      return;
    }

    final updated = fresh.copyWith(
      rentAmount: newRentAmount,
      updatedAt: DateTime.now(),
    );
    await _propertyService.updateProperty(updated);

    final tenants = await _tenantService.getActiveTenantsForPropertyOnce(
      property.id,
      landlordId: landlordUserId,
    );

    const chunk = 400;
    for (var i = 0; i < tenants.length; i += chunk) {
      final batch = _firestore.batch();
      final slice = tenants.skip(i).take(chunk).toList();
      for (final t in slice) {
        batch.update(
          _firestore.collection('tenants').doc(t.id),
          {
            'monthlyRent': newRentAmount,
            'currency': updated.currency,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    }

    final direction = newRentAmount > oldRent ? 'increased' : 'reduced';
    final propertyLabel = updated.name.trim().isEmpty ? 'this property' : updated.name.trim();
    final message =
        'Rent has been $direction for $propertyLabel. '
        'Monthly rent is now ${newRentAmount.toStringAsFixed(0)} ${updated.currency} '
        '(previously ${oldRent.toStringAsFixed(0)} ${updated.currency}).';

    await _maintenanceService.addAnnouncement(
      propertyId: property.id,
      landlordId: landlordUserId,
      targetTenantId: null,
      authorId: landlordUserId,
      authorRole: 'landlord',
      authorName: landlordDisplayName.trim().isEmpty ? 'Landlord' : landlordDisplayName.trim(),
      message: message,
    );
  }
}
