import 'caretaker_service.dart';
import 'maintenance_service.dart';
import 'payment_service.dart';
import 'property_service.dart';
import 'room_service.dart';
import 'tenant_service.dart';

/// Deletes a property and archives tenants/caretakers into **Old documents**,
/// then removes rooms, payments, and maintenance for that property.
class PropertyDeletionService {
  PropertyDeletionService({
    PropertyService? propertyService,
    TenantService? tenantService,
    CaretakerService? caretakerService,
    RoomService? roomService,
    PaymentService? paymentService,
    MaintenanceService? maintenanceService,
  })  : _propertyService = propertyService ?? PropertyService(),
        _tenantService = tenantService ?? TenantService(),
        _caretakerService = caretakerService ?? CaretakerService(),
        _roomService = roomService ?? RoomService(),
        _paymentService = paymentService ?? PaymentService(),
        _maintenanceService = maintenanceService ?? MaintenanceService();

  final PropertyService _propertyService;
  final TenantService _tenantService;
  final CaretakerService _caretakerService;
  final RoomService _roomService;
  final PaymentService _paymentService;
  final MaintenanceService _maintenanceService;

  /// Verifies the property belongs to [landlordId], then runs the cascade.
  Future<void> deletePropertyForLandlord({
    required String propertyId,
    required String landlordId,
  }) async {
    if (propertyId.isEmpty || landlordId.isEmpty) {
      throw 'Invalid property or landlord';
    }
    final property = await _propertyService.getPropertyById(propertyId);
    if (property == null) {
      throw 'Property not found';
    }
    if (property.landlordId != landlordId) {
      throw 'You do not own this property';
    }
    final propertyName = property.name;

    await _tenantService.archiveTenantsForDeletedProperty(
      propertyId: propertyId,
      landlordId: landlordId,
      propertyName: propertyName,
    );
    await _caretakerService.archiveCaretakersForDeletedProperty(
      propertyId: propertyId,
      landlordId: landlordId,
      propertyName: propertyName,
    );
    await _roomService.deleteAllRoomsForProperty(propertyId);
    await _paymentService.deletePaymentsForProperty(propertyId);
    await _maintenanceService.deleteAllMaintenanceForProperty(
      propertyId: propertyId,
      landlordId: landlordId,
    );
    await _propertyService.deleteProperty(propertyId);
  }
}
