import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../models/caretaker_model.dart';
import '../../providers/auth_provider.dart';
import '../../models/tenant_model.dart';
import '../../models/property_model.dart';
import '../../models/user_document_model.dart';
import '../../models/user_model.dart';
import '../../services/caretaker_service.dart';
import '../../services/tenant_service.dart';
import '../../services/property_service.dart';
import '../../services/user_document_service.dart';
import '../../utils/pdf_text.dart';

/// Full detail for one person (caretaker or tenant): info, document images, next of kin.
/// Route: /details/person/caretaker/:id or /details/person/tenant/:id
class PersonDetailScreen extends StatelessWidget {
  final String type; // 'caretaker' | 'tenant'
  final String id;

  const PersonDetailScreen({
    super.key,
    required this.type,
    required this.id,
  });

  @override
  Widget build(BuildContext context) {
    final isCaretaker = type == 'caretaker';
    if (isCaretaker) {
      return _CaretakerDetailBody(caretakerId: id);
    } else {
      return _TenantDetailBody(tenantId: id);
    }
  }
}

String _formatDate(DateTime? d) {
  if (d == null) return '-';
  return '${d.day}/${d.month}/${d.year}';
}

String _genderLabel(String? g) {
  if (g == null || g.isEmpty) return '-';
  switch (g.toLowerCase()) {
    case 'male': return 'Male';
    case 'female': return 'Female';
    case 'other': return 'Other';
    default: return g;
  }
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
        Text(value.isEmpty ? '-' : value, style: AppTextStyles.bodyMedium),
      ],
    ),
  );
}

class _CaretakerDetailBody extends StatelessWidget {
  final String caretakerId;

  const _CaretakerDetailBody({required this.caretakerId});

  @override
  Widget build(BuildContext context) {
    final caretakerService = CaretakerService();
    final propertyService = PropertyService();
    final userDocumentService = UserDocumentService();

    return FutureBuilder<CaretakerModel?>(
      future: caretakerService.getCaretakerById(caretakerId),
      builder: (context, careSnap) {
        if (careSnap.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Caretaker'), backgroundColor: AppColors.primary, foregroundColor: Colors.white, leading: buildBackLeading(context)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final caretaker = careSnap.data;
        if (caretaker == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Caretaker'), backgroundColor: AppColors.primary, foregroundColor: Colors.white, leading: buildBackLeading(context)),
            body: const Center(child: Text('Caretaker not found')),
          );
        }

        final currentUser = context.read<AuthProvider>().currentUser;
        final caretakerEmail = (caretaker.caretakerEmail ?? caretaker.email ?? '').trim().toLowerCase();
        final isSelf = currentUser != null &&
            caretakerEmail.isNotEmpty &&
            currentUser.email.trim().toLowerCase() == caretakerEmail;
        final effectiveUserId = (caretaker.userId != null && caretaker.userId!.isNotEmpty)
            ? caretaker.userId
            : (isSelf ? currentUser!.id : null);
        if (isSelf && (caretaker.userId == null || caretaker.userId!.isEmpty)) {
          CaretakerService().updateCaretakerUserId(caretaker.id, currentUser!.id).catchError((_) {});
        }

        return FutureBuilder<PropertyModel?>(
          future: caretaker.propertyId.trim().isEmpty
              ? Future<PropertyModel?>.value(null)
              : propertyService.getPropertyById(caretaker.propertyId),
          builder: (context, propSnap) {
            final property = propSnap.data;
            final propertyName =
                property?.name ?? caretaker.archivedPropertyName ?? '—';

            return Scaffold(
              appBar: AppBar(
                title: Text(caretaker.fullName),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                leading: buildBackLeading(context),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.print),
                    tooltip: 'Print',
                    onPressed: () => _printCaretakerPdf(context, caretaker, propertyName, property?.logoUrl, false),
                  ),
                  IconButton(
                    icon: const Icon(Icons.save_alt),
                    tooltip: 'Save PDF',
                    onPressed: () => _printCaretakerPdf(context, caretaker, propertyName, property?.logoUrl, true),
                  ),
                ],
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSizes.paddingMedium),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Passport / photo from documents
                    _PhotoSection(userId: effectiveUserId, userDocumentService: userDocumentService),
                    const SizedBox(height: AppSizes.paddingLarge),
                    Text('Property', style: AppTextStyles.heading3),
                    _detailRow('Assigned property', propertyName),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text('Personal information', style: AppTextStyles.heading3),
                    _detailRow('Full name', caretaker.fullName),
                    _detailRow('NIN', caretaker.nin),
                    _detailRow('Gender', _genderLabel(caretaker.gender)),
                    _detailRow('Date of birth', _formatDate(caretaker.dateOfBirth)),
                    _detailRow('Phone', caretaker.phoneNumber),
                    _detailRow('Email', caretaker.email),
                    if (caretaker.disabilities != null && caretaker.disabilities!.isNotEmpty)
                      _detailRow('Disabilities', caretaker.disabilities!),
                    if (caretaker.healthComplications != null && caretaker.healthComplications!.isNotEmpty)
                      _detailRow('Health complications', caretaker.healthComplications!),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text('Next of kin', style: AppTextStyles.heading3),
                    _detailRow('Name', caretaker.nextOfKinName ?? '-'),
                    _detailRow('Phone', caretaker.nextOfKinPhone ?? '-'),
                    _detailRow('Address', caretaker.nextOfKinAddress ?? '-'),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text('Documents', style: AppTextStyles.heading3),
                    _DocumentsSection(
                      userId: effectiveUserId,
                      userDocumentService: userDocumentService,
                      landlordId: currentUser?.role == UserRole.landlord ? currentUser?.id : null,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _TenantDetailBody extends StatelessWidget {
  final String tenantId;

  const _TenantDetailBody({required this.tenantId});

  @override
  Widget build(BuildContext context) {
    final tenantService = TenantService();
    final propertyService = PropertyService();
    final userDocumentService = UserDocumentService();

    return FutureBuilder<TenantModel?>(
      future: tenantService.getTenantById(tenantId),
      builder: (context, tenantSnap) {
        if (tenantSnap.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Tenant'), backgroundColor: AppColors.primary, foregroundColor: Colors.white, leading: buildBackLeading(context)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final tenant = tenantSnap.data;
        if (tenant == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Tenant'), backgroundColor: AppColors.primary, foregroundColor: Colors.white, leading: buildBackLeading(context)),
            body: const Center(child: Text('Tenant not found')),
          );
        }

        final name = tenant.additionalInfo?['fullName'] ?? tenant.tenantEmail ?? 'Tenant';
        final phone = tenant.additionalInfo?['phoneNumber'] ?? '';
        final email = tenant.tenantEmail ?? tenant.additionalInfo?['email'] ?? '';

        final currentUser = context.read<AuthProvider>().currentUser;
        final tenantEmail = (tenant.tenantEmail ?? tenant.additionalInfo?['email'] ?? '').trim().toLowerCase();
        final isSelf = currentUser != null &&
            tenantEmail.isNotEmpty &&
            currentUser.email.trim().toLowerCase() == tenantEmail;
        final effectiveUserId = tenant.userId.isNotEmpty
            ? tenant.userId
            : (isSelf ? currentUser!.id : null);
        if (isSelf && tenant.userId.isEmpty) {
          TenantService().updateTenantUserId(tenant.id, currentUser!.id).catchError((_) {});
        }

        return FutureBuilder<PropertyModel?>(
          future: tenant.propertyId.trim().isEmpty
              ? Future<PropertyModel?>.value(null)
              : propertyService.getPropertyById(tenant.propertyId),
          builder: (context, propSnap) {
            final property = propSnap.data;
            final propertyName =
                property?.name ?? tenant.archivedPropertyName ?? '-';

            return Scaffold(
              appBar: AppBar(
                title: Text(name),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                leading: buildBackLeading(context),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.print),
                    tooltip: 'Print',
                    onPressed: () => _printTenantDetailPdf(context, tenant, propertyName, property?.logoUrl, name, phone, email, false),
                  ),
                  IconButton(
                    icon: const Icon(Icons.save_alt),
                    tooltip: 'Save PDF',
                    onPressed: () => _printTenantDetailPdf(context, tenant, propertyName, property?.logoUrl, name, phone, email, true),
                  ),
                ],
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSizes.paddingMedium),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PhotoSection(userId: effectiveUserId, userDocumentService: userDocumentService),
                    const SizedBox(height: AppSizes.paddingLarge),
                    Text('Property & room', style: AppTextStyles.heading3),
                    _detailRow('Property', propertyName),
                    _detailRow('Room', tenant.unitNumber),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text('Personal information', style: AppTextStyles.heading3),
                    _detailRow('Full name', name),
                    _detailRow('NIN', tenant.nationalId ?? '-'),
                    _detailRow('Gender', _genderLabel(tenant.gender)),
                    _detailRow('Date of birth', _formatDate(tenant.dateOfBirth)),
                    _detailRow('Phone', phone),
                    _detailRow('Email', email),
                    _detailRow('Move-in date', _formatDate(tenant.moveInDate)),
                    if (tenant.moveOutDate != null) _detailRow('Move-out date', _formatDate(tenant.moveOutDate)),
                    if (tenant.disabilities != null && tenant.disabilities!.isNotEmpty)
                      _detailRow('Disabilities', tenant.disabilities!),
                    if (tenant.healthComplications != null && tenant.healthComplications!.isNotEmpty)
                      _detailRow('Health complications', tenant.healthComplications!),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text('Next of kin', style: AppTextStyles.heading3),
                    _detailRow('Name', tenant.nextOfKinName ?? '-'),
                    _detailRow('Phone', tenant.nextOfKinPhone ?? '-'),
                    _detailRow('Address', tenant.nextOfKinAddress ?? '-'),
                    const SizedBox(height: AppSizes.paddingMedium),
                    Text('Documents', style: AppTextStyles.heading3),
                    _DocumentsSection(
                      userId: effectiveUserId,
                      userDocumentService: userDocumentService,
                      landlordId: currentUser?.role == UserRole.landlord ? currentUser?.id : null,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Uses the same one-time read as Rooms (getDocumentsByUser().first) so photo loads consistently.
class _PhotoSection extends StatelessWidget {
  final String? userId;
  final UserDocumentService userDocumentService;

  const _PhotoSection({this.userId, required this.userDocumentService});

  @override
  Widget build(BuildContext context) {
    if (userId == null || userId!.isEmpty) {
      return Center(
        child: CircleAvatar(
          radius: 50,
          backgroundColor: AppColors.primary.withValues(alpha: 0.2),
          child: Icon(Icons.person, size: 50, color: AppColors.primary),
        ),
      );
    }

    return FutureBuilder<List<UserDocumentModel>>(
      future: userDocumentService.getDocumentsByUser(userId!).first,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return Center(
            child: SizedBox(
              width: 50,
              height: 50,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
            ),
          );
        }
        if (snap.hasError || !snap.hasData) {
          return Center(
            child: CircleAvatar(
              radius: 50,
              backgroundColor: AppColors.primary.withValues(alpha: 0.2),
              child: Icon(Icons.person, size: 50, color: AppColors.primary),
            ),
          );
        }
        final docs = snap.data ?? [];
        final photoDoc = docs.where((d) => d.type == UserDocumentType.passportPhoto).toList();
        final url = photoDoc.isNotEmpty ? photoDoc.first.fileUrl : null;

        return Center(
          child: CircleAvatar(
            radius: 50,
            backgroundColor: AppColors.primary.withValues(alpha: 0.2),
            backgroundImage: url != null && url.isNotEmpty ? NetworkImage(url) : null,
            child: url == null || url.isEmpty
                ? Icon(Icons.person, size: 50, color: AppColors.primary)
                : null,
          ),
        );
      },
    );
  }
}

/// Uses the same one-time read as Rooms (getDocumentsByUser().first) so documents load consistently.
class _DocumentsSection extends StatelessWidget {
  final String? userId;
  final UserDocumentService userDocumentService;
  final String? landlordId;

  const _DocumentsSection({
    this.userId,
    required this.userDocumentService,
    this.landlordId,
  });

  @override
  Widget build(BuildContext context) {
    if (userId == null || userId!.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSizes.paddingSmall),
        child: Text(
          'No documents (user not yet activated).',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
      );
    }

    return FutureBuilder<List<UserDocumentModel>>(
      future: userDocumentService.getDocumentsByUser(userId!).first,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: AppSizes.paddingSmall),
            child: Center(child: SizedBox(height: 32, width: 32, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        if (snap.hasError || !snap.hasData) {
          return Padding(
            padding: const EdgeInsets.only(top: AppSizes.paddingSmall),
            child: Text(
              'No documents to show. Tenant can upload and submit from My Documents.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
          );
        }
        final docs = snap.data ?? [];
        if (docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: AppSizes.paddingSmall),
            child: Text(
              'No documents uploaded.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
          );
        }

        final hasSubmitted = docs.any((d) => d.submittedToLandlordAt != null);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (landlordId != null && hasSubmitted) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: AppSizes.paddingSmall),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await userDocumentService.allowResubmit(userId!, landlordId!);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Resubmit allowed. They can update and submit once.')),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed: $e')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.refresh, size: 20),
                  label: const Text('Allow document resubmit (once)'),
                ),
              ),
            ],
            ...docs.map((doc) {
            return Card(
              margin: const EdgeInsets.only(bottom: AppSizes.paddingSmall),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSizes.paddingSmall),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            doc.type.displayName,
                            style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (doc.submittedToLandlordAt != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Submitted ${_formatDate(doc.submittedToLandlordAt!)}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => _showFullImage(context, doc.fileUrl, doc.type.displayName),
                    child: Image.network(
                      doc.fileUrl,
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return SizedBox(
                          height: 200,
                          child: Center(child: CircularProgressIndicator(value: progress.expectedTotalBytes != null ? progress.cumulativeBytesLoaded / (progress.expectedTotalBytes ?? 1) : null)),
                        );
                      },
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 200,
                        child: Center(child: Icon(Icons.broken_image_outlined, size: 48)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          ],
        );
      },
    );
  }
}

void _showFullImage(BuildContext context, String url, String title) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: AppTextStyles.bodyMedium),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
          Flexible(
            child: InteractiveViewer(
              child: Image.network(url, fit: BoxFit.contain),
            ),
          ),
        ],
      ),
    ),
  );
}

// --- PDF export for caretaker and tenant details ---

pw.Widget _pdfRow(String label, String value) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        pw.SizedBox(height: 2),
        pw.Text(pdfSafe(value.isEmpty ? '-' : value), style: const pw.TextStyle(fontSize: 12)),
      ],
    ),
  );
}

Future<void> _printCaretakerPdf(
  BuildContext context,
  CaretakerModel caretaker,
  String propertyName,
  String? propertyLogoUrl,
  bool saveOnly,
) async {
  try {
    pw.ImageProvider? photoProvider;
    if (caretaker.userId != null && caretaker.userId!.isNotEmpty) {
      try {
        final docs = await UserDocumentService().getDocumentsByUser(caretaker.userId!).first;
        final photoDocs = docs.where((d) => d.type == UserDocumentType.passportPhoto).toList();
        if (photoDocs.isNotEmpty && photoDocs.first.fileUrl.isNotEmpty) {
          photoProvider = await networkImage(photoDocs.first.fileUrl);
        }
      } catch (_) {}
    }

    pw.ImageProvider? logoProvider;
    if (propertyLogoUrl != null && propertyLogoUrl.isNotEmpty) {
      try {
        logoProvider = await networkImage(propertyLogoUrl);
      } catch (_) {}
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
                'Category: CARETAKER',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
              ),
              pw.SizedBox(height: 12),
              if (photoProvider != null) ...[
                pw.Center(child: pw.Image(photoProvider, width: 100, height: 100, fit: pw.BoxFit.cover)),
                pw.Center(child: pw.Text('Passport photo', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600))),
                pw.SizedBox(height: 12),
              ],
              _pdfRow('Assigned property', propertyName),
              _pdfRow('Full name', caretaker.fullName),
              _pdfRow('NIN', caretaker.nin),
              _pdfRow('Gender', _genderLabel(caretaker.gender)),
              _pdfRow('Date of birth', _formatDate(caretaker.dateOfBirth)),
              _pdfRow('Phone', caretaker.phoneNumber),
              _pdfRow('Email', caretaker.email),
              if (caretaker.disabilities != null && caretaker.disabilities!.isNotEmpty) _pdfRow('Disabilities', caretaker.disabilities!),
              if (caretaker.healthComplications != null && caretaker.healthComplications!.isNotEmpty) _pdfRow('Health complications', caretaker.healthComplications!),
              pw.SizedBox(height: 12),
              pw.Text('Next of kin', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 4),
              _pdfRow('Name', caretaker.nextOfKinName ?? '-'),
              _pdfRow('Phone', caretaker.nextOfKinPhone ?? '-'),
              _pdfRow('Address', caretaker.nextOfKinAddress ?? '-'),
              pw.SizedBox(height: 16),
              pw.Text('Generated by MRMS', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
            ],
          );
          if (logoProvider != null) {
            return pw.Stack(
              children: [
                pw.Positioned(left: 0, right: 0, top: 0, bottom: 0, child: pw.Center(child: pw.Opacity(opacity: 0.15, child: pw.Image(logoProvider, width: 220, height: 220, fit: pw.BoxFit.contain)))),
                content,
              ],
            );
          }
          return content;
        },
      ),
    );
    final bytes = await doc.save();
    final safeName = caretaker.fullName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final filename = 'caretaker_${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    if (saveOnly) {
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } else {
      await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => bytes, name: filename);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(saveOnly ? 'PDF ready to share or save' : 'Print dialog opened')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }
}

Future<void> _printTenantDetailPdf(
  BuildContext context,
  TenantModel tenant,
  String propertyName,
  String? propertyLogoUrl,
  String name,
  String phone,
  String email,
  bool saveOnly,
) async {
  try {
    pw.ImageProvider? photoProvider;
    if (tenant.userId.isNotEmpty) {
      try {
        final docs = await UserDocumentService().getDocumentsByUser(tenant.userId).first;
        final photoDocs = docs.where((d) => d.type == UserDocumentType.passportPhoto).toList();
        if (photoDocs.isNotEmpty && photoDocs.first.fileUrl.isNotEmpty) {
          photoProvider = await networkImage(photoDocs.first.fileUrl);
        }
      } catch (_) {}
    }

    pw.ImageProvider? logoProvider;
    if (propertyLogoUrl != null && propertyLogoUrl.isNotEmpty) {
      try {
        logoProvider = await networkImage(propertyLogoUrl);
      } catch (_) {}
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
                pw.Center(child: pw.Image(photoProvider, width: 100, height: 100, fit: pw.BoxFit.cover)),
                pw.Center(child: pw.Text('Passport photo', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600))),
                pw.SizedBox(height: 12),
              ],
              _pdfRow('Property', propertyName),
              _pdfRow('Room', tenant.unitNumber),
              _pdfRow('Full name', name),
              _pdfRow('NIN', tenant.nationalId ?? '-'),
              _pdfRow('Gender', _genderLabel(tenant.gender)),
              _pdfRow('Date of birth', _formatDate(tenant.dateOfBirth)),
              _pdfRow('Phone', phone.isEmpty ? '-' : phone),
              _pdfRow('Email', email.isEmpty ? '-' : email),
              _pdfRow('Move-in date', _formatDate(tenant.moveInDate)),
              if (tenant.moveOutDate != null) _pdfRow('Move-out date', _formatDate(tenant.moveOutDate)),
              if (tenant.disabilities != null && tenant.disabilities!.isNotEmpty) _pdfRow('Disabilities', tenant.disabilities!),
              if (tenant.healthComplications != null && tenant.healthComplications!.isNotEmpty) _pdfRow('Health complications', tenant.healthComplications!),
              pw.SizedBox(height: 12),
              pw.Text('Next of kin', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 4),
              _pdfRow('Name', tenant.nextOfKinName ?? '-'),
              _pdfRow('Phone', tenant.nextOfKinPhone ?? '-'),
              _pdfRow('Address', tenant.nextOfKinAddress ?? '-'),
              pw.SizedBox(height: 16),
              pw.Text('Generated by MRMS', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
            ],
          );
          if (logoProvider != null) {
            return pw.Stack(
              children: [
                pw.Positioned(left: 0, right: 0, top: 0, bottom: 0, child: pw.Center(child: pw.Opacity(opacity: 0.15, child: pw.Image(logoProvider, width: 220, height: 220, fit: pw.BoxFit.contain)))),
                content,
              ],
            );
          }
          return content;
        },
      ),
    );
    final bytes = await doc.save();
    final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final filename = 'tenant_${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    if (saveOnly) {
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } else {
      await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => bytes, name: filename);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(saveOnly ? 'PDF ready to share or save' : 'Print dialog opened')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }
}
