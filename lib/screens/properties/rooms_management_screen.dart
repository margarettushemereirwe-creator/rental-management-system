import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../models/property_model.dart';
import '../../models/room_model.dart';
import '../../models/tenant_model.dart';
import '../../models/user_document_model.dart';
import '../../services/room_service.dart';
import '../../services/tenant_service.dart';
import '../../services/user_document_service.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../utils/pdf_text.dart';
import 'adjust_property_rent_dialog.dart';

class RoomsManagementScreen extends StatelessWidget {
  final PropertyModel property;

  const RoomsManagementScreen({
    super.key,
    required this.property,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final bool isLandlord = user?.role == UserRole.landlord;
    final bool isCaretaker = user?.role == UserRole.caretaker;

    // Only block non-landlord, non-caretaker (e.g. tenant)
    if (!isLandlord && !isCaretaker) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Rooms'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingLarge),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 64,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(height: AppSizes.paddingMedium),
                Text(
                  'Only landlords can manage rooms.',
                  style: AppTextStyles.heading3.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
      );
    }

    final roomService = RoomService();
    final tenantService = TenantService();
    final userDocumentService = UserDocumentService();

    Future<void> onOccupiedRoomTap(BuildContext context, RoomModel room) async {
      if (room.tenantId == null || room.tenantId!.isEmpty) return;
      try {
        final tenant = await tenantService.getTenantById(room.tenantId!);
        if (tenant == null || !context.mounted) return;

        String? passportPhotoUrl;
        if (tenant.userId.isNotEmpty) {
          try {
            final docs = await userDocumentService.getDocumentsByUser(tenant.userId).first;
            final photoDocs = docs.where((d) => d.type == UserDocumentType.passportPhoto).toList();
            passportPhotoUrl = photoDocs.isNotEmpty ? photoDocs.first.fileUrl : null;
          } catch (_) {}
        }

        if (!context.mounted) return;
        showTenantDetailSheet(
          context,
          tenant: tenant,
          roomName: room.name,
          passportPhotoUrl: passportPhotoUrl,
          propertyName: property.name,
          propertyLogoUrl: property.logoUrl,
        );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not load tenant: $e')),
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Rooms - ${property.name}'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        actions: [
          if (isLandlord && user != null)
            IconButton(
              icon: const Icon(Icons.currency_exchange),
              tooltip: 'Adjust rent',
              onPressed: () => showAdjustPropertyRentDialog(
                context,
                property: property,
                landlord: user,
              ),
            ),
        ],
      ),
      body: StreamBuilder<List<RoomModel>>(
        stream: roomService.getRoomsByProperty(property.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Text(
                  'Failed to load rooms: ${snapshot.error}',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.error,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final rooms = snapshot.data ?? [];

          if (rooms.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.meeting_room_outlined,
                      size: 80,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text(
                      'No rooms configured',
                      style: AppTextStyles.heading3.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSizes.paddingSmall),
                    Text(
                      'Rooms are created when you add an apartment, hostel or commercial property with unit names.',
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

          return ListView.separated(
            padding: const EdgeInsets.all(AppSizes.paddingMedium),
            itemCount: rooms.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSizes.paddingSmall),
            itemBuilder: (context, index) {
              final room = rooms[index];
              final isEmpty = room.status == RoomStatus.empty;
              final isOccupied = room.status == RoomStatus.occupied;
              final isMaintenance = room.status == RoomStatus.maintenance;

              Color statusColor;
              String statusLabel;

              if (isEmpty) {
                statusColor = AppColors.success;
                statusLabel = 'Empty';
              } else if (isOccupied) {
                statusColor = AppColors.accent;
                statusLabel = 'Occupied';
              } else if (isMaintenance) {
                statusColor = AppColors.warning;
                statusLabel = 'Maintenance';
              } else {
                statusColor = AppColors.textSecondary;
                statusLabel = room.status.toString();
              }

              return Card(
                child: ListTile(
                  onTap: isOccupied ? () => onOccupiedRoomTap(context, room) : null,
                  leading: CircleAvatar(
                    backgroundColor: statusColor.withValues(alpha: 0.1),
                    child: Icon(
                      isEmpty
                          ? Icons.meeting_room_outlined
                          : isMaintenance
                              ? Icons.build_outlined
                              : Icons.person_outline,
                      color: statusColor,
                    ),
                  ),
                  title: Text(
                    room.name,
                    style: AppTextStyles.bodyMedium,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Chip(
                        label: Text(
                          statusLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                        backgroundColor: statusColor,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      if (room.tenantName != null && room.tenantName!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Tenant: ${room.tenantName}',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

void showTenantDetailSheet(
  BuildContext context, {
  required TenantModel tenant,
  required String roomName,
  String? passportPhotoUrl,
  required String propertyName,
  String? propertyLogoUrl,
}) {
  final name = tenant.additionalInfo?['fullName'] ?? tenant.tenantEmail ?? 'Tenant';
  final phone = tenant.additionalInfo?['phoneNumber'] ?? '';
  final email = tenant.tenantEmail ?? tenant.additionalInfo?['email'] ?? '';

  String formatDate(DateTime? d) {
    if (d == null) return '-';
    return '${d.day}/${d.month}/${d.year}';
  }

  String genderLabel(String? g) {
    if (g == null || g.isEmpty) return '-';
    switch (g.toLowerCase()) {
      case 'male': return 'Male';
      case 'female': return 'Female';
      case 'other': return 'Other';
      default: return g;
    }
  }

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (ctx, scrollController) => SingleChildScrollView(
        controller: scrollController,
        padding: const EdgeInsets.all(AppSizes.paddingLarge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: CircleAvatar(
                radius: 50,
                backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                backgroundImage: passportPhotoUrl != null && passportPhotoUrl.isNotEmpty
                    ? NetworkImage(passportPhotoUrl)
                    : null,
                child: passportPhotoUrl == null || passportPhotoUrl.isEmpty
                    ? Icon(Icons.person, size: 50, color: AppColors.primary)
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Passport photo',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: AppSizes.paddingLarge),
            _detailRow('Occupied room', roomName),
            _detailRow('Name', name),
            _detailRow('NIN', tenant.nationalId ?? '-'),
            _detailRow('Gender', genderLabel(tenant.gender)),
            _detailRow('Date of birth', formatDate(tenant.dateOfBirth)),
            _detailRow('Phone number', phone.isEmpty ? '-' : phone),
            _detailRow('Email', email.isEmpty ? '-' : email),
            const SizedBox(height: AppSizes.paddingLarge),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _printTenantPdf(
                      context: ctx,
                      tenant: tenant,
                      roomName: roomName,
                      name: name,
                      phone: phone,
                      email: email,
                      formatDate: formatDate,
                      genderLabel: genderLabel,
                      passportPhotoUrl: passportPhotoUrl,
                      propertyName: propertyName,
                      propertyLogoUrl: propertyLogoUrl,
                      printOnly: true,
                    ),
                    icon: const Icon(Icons.print),
                    label: const Text('Print'),
                  ),
                ),
                const SizedBox(width: AppSizes.paddingSmall),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _printTenantPdf(
                      context: ctx,
                      tenant: tenant,
                      roomName: roomName,
                      name: name,
                      phone: phone,
                      email: email,
                      formatDate: formatDate,
                      genderLabel: genderLabel,
                      passportPhotoUrl: passportPhotoUrl,
                      propertyName: propertyName,
                      propertyLogoUrl: propertyLogoUrl,
                      printOnly: false,
                    ),
                    icon: const Icon(Icons.save_alt),
                    label: const Text('Save PDF'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.paddingSmall),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _printTenantPdf({
  required BuildContext context,
  required TenantModel tenant,
  required String roomName,
  required String name,
  required String phone,
  required String email,
  required String Function(DateTime?) formatDate,
  required String Function(String?) genderLabel,
  String? passportPhotoUrl,
  required String propertyName,
  String? propertyLogoUrl,
  required bool printOnly,
}) async {
  try {
    pw.ImageProvider? photoProvider;
    if (passportPhotoUrl != null && passportPhotoUrl.isNotEmpty) {
      try {
        photoProvider = await networkImage(passportPhotoUrl);
      } catch (_) {
        photoProvider = null;
      }
    }

    pw.ImageProvider? logoProvider;
    if (propertyLogoUrl != null && propertyLogoUrl.isNotEmpty) {
      try {
        logoProvider = await networkImage(propertyLogoUrl);
      } catch (_) {
        logoProvider = null;
      }
    }

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context ctx) {
          final content = pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                propertyName.toUpperCase(),
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Category: TENANT',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
              ),
              pw.SizedBox(height: 12),
              if (photoProvider != null) ...[
                pw.Center(
                  child: pw.Image(photoProvider, width: 100, height: 100, fit: pw.BoxFit.cover),
                ),
                pw.Center(
                  child: pw.Text(
                    'Passport photo',
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                  ),
                ),
                pw.SizedBox(height: 12),
              ],
              _pdfRow('Occupied room', roomName),
              _pdfRow('Name', name),
              _pdfRow('NIN', tenant.nationalId ?? '-'),
              _pdfRow('Gender', genderLabel(tenant.gender)),
              _pdfRow('Date of birth', formatDate(tenant.dateOfBirth)),
              _pdfRow('Phone number', phone.isEmpty ? '-' : phone),
              _pdfRow('Email', email.isEmpty ? '-' : email),
              pw.SizedBox(height: 16),
              pw.Text(
                'Generated by MRMS',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
              ),
            ],
          );
          if (logoProvider != null) {
            return pw.Stack(
              children: [
                pw.Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: pw.Center(
                    child: pw.Opacity(
                      opacity: 0.15,
                      child: pw.Image(logoProvider, width: 220, height: 220, fit: pw.BoxFit.contain),
                    ),
                  ),
                ),
                content,
              ],
            );
          }
          return content;
        },
      ),
    );
    final bytes = await doc.save();
    final filename = 'tenant_${roomName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    if (printOnly) {
      await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => bytes, name: filename);
    } else {
      await Printing.sharePdf(bytes: bytes, filename: filename);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(printOnly ? 'Print dialog opened' : 'PDF ready to share or save')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    }
  }
}

pw.Widget _pdfRow(String label, String value) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 2),
        pw.Text(pdfSafe(value), style: const pw.TextStyle(fontSize: 12)),
      ],
    ),
  );
}

Widget _detailRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: AppSizes.paddingSmall),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(value, style: AppTextStyles.bodyMedium),
      ],
    ),
  );
}

