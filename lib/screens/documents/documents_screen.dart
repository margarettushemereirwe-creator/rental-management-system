import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/user_document_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/user_document_service.dart';
import '../../services/tenant_service.dart';
import '../../services/caretaker_service.dart';
import '../../utils/constants.dart';
import '../../utils/confirm_dialog.dart';
import '../../utils/app_bar_leading.dart';
import '../../widgets/common/app_drawer.dart';
import 'landlord_documents_view.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final UserDocumentService _docService = UserDocumentService();
  final ImagePicker _picker = ImagePicker();
  bool _landlordIdBackfillScheduled = false;

  Future<void> _pickAndUpload({
    required UserModel user,
    required UserDocumentType type,
    required String ownerRole,
    String? landlordId,
    ImageSource source = ImageSource.gallery,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    final file = File(picked.path);
    // Ensure we have landlordId for tenant/caretaker so the landlord can view in Details
    final isCaretaker = ownerRole == 'caretaker';
    final effectiveLandlordId = landlordId ?? await _getLandlordId(user, isCaretaker);
    final propertyId = await _getPropertyIdForUploader(user, isCaretaker);

    try {
      await _docService.addDocument(
        userId: user.id,
        ownerRole: ownerRole,
        type: type,
        imageFile: file,
        ownerName: user.fullName,
        landlordId: effectiveLandlordId,
        propertyId: propertyId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document uploaded')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    }
  }

  void _showImageSourceChoice(
    BuildContext context, {
    required UserModel user,
    required UserDocumentType type,
    required String ownerRole,
    String? landlordId,
  }) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUpload(user: user, type: type, ownerRole: ownerRole, landlordId: landlordId, source: ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUpload(user: user, type: type, ownerRole: ownerRole, landlordId: landlordId, source: ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteDoc(UserDocumentModel doc) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete document',
      message: 'Remove "${doc.type.displayName}"?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await _docService.deleteDocument(doc.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document removed')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $e')),
      );
    }
  }

  /// Gets landlordId for tenant/caretaker. If record is not yet linked (userId empty),
  /// looks up by email and links the record so future uploads and Details work.
  Future<String?> _getLandlordId(UserModel user, bool isCaretaker) async {
    final tenantService = TenantService();
    final caretakerService = CaretakerService();
    if (isCaretaker) {
      var c = await caretakerService.getCaretakerByUserId(user.id);
      if (c == null && user.email.isNotEmpty) {
        c = await caretakerService.getCaretakerByEmail(user.email);
        if (c != null) {
          await caretakerService.updateCaretakerUserId(c.id, user.id);
        }
      }
      return c?.landlordId;
    } else {
      var t = await tenantService.getTenantByUserId(user.id);
      if (t == null && user.email.isNotEmpty) {
        t = await tenantService.getTenantByEmail(user.email);
        if (t != null) {
          await tenantService.updateTenantUserId(t.id, user.id);
        }
      }
      return t?.landlordId;
    }
  }

  /// Property linked to the uploader (for landlord grouping on new uploads).
  Future<String?> _getPropertyIdForUploader(UserModel user, bool isCaretaker) async {
    final tenantService = TenantService();
    final caretakerService = CaretakerService();
    if (isCaretaker) {
      var c = await caretakerService.getCaretakerByUserId(user.id);
      if (c == null && user.email.isNotEmpty) {
        c = await caretakerService.getCaretakerByEmail(user.email);
      }
      final pid = c?.propertyId.trim();
      return (pid != null && pid.isNotEmpty) ? pid : null;
    } else {
      var t = await tenantService.getTenantByUserId(user.id);
      if (t == null && user.email.isNotEmpty) {
        t = await tenantService.getTenantByEmail(user.email);
      }
      final pid = t?.propertyId.trim();
      return (pid != null && pid.isNotEmpty) ? pid : null;
    }
  }

  String _formatDocDate(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }

  Future<void> _submitToLandlord(BuildContext context, String userId, String? landlordId) async {
    try {
      await _docService.submitDocumentsToLandlord(userId, landlordId: landlordId, revokeResubmit: true);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Documents submitted to landlord. They can view them under your profile.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Submit failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final role = user?.role;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Documents'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: const Center(child: Text('Please sign in')),
      );
    }

    final isCaretaker = role == UserRole.caretaker;
    final isTenant = role == UserRole.tenant;
    final isLandlord = role == UserRole.landlord;
    final allowedTypes = isCaretaker
        ? UserDocumentType.caretakerTypes
        : isTenant
            ? UserDocumentType.tenantTypes
            : <UserDocumentType>[];

    if (isLandlord) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Documents'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        drawer: const AppDrawer(),
        body: LandlordDocumentsView(
          landlordId: user.id,
          docService: _docService,
        ),
      );
    }

    if (!isCaretaker && !isTenant) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Documents'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        drawer: const AppDrawer(),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.description_outlined, size: 80, color: AppColors.textSecondary),
              const SizedBox(height: AppSizes.paddingMedium),
              Text(
                'Documents',
                style: AppTextStyles.heading3.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSizes.paddingSmall),
              Text(
                'Caretakers and tenants can upload their documents here.',
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final ownerRole = isCaretaker ? 'caretaker' : 'tenant';

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Documents'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: FutureBuilder<String?>(
        future: _getLandlordId(user, isCaretaker),
        builder: (context, landlordSnap) {
          final landlordId = landlordSnap.data;
          if (landlordSnap.hasData &&
              landlordId != null &&
              landlordId.isNotEmpty &&
              !_landlordIdBackfillScheduled) {
            _landlordIdBackfillScheduled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _docService.ensureLandlordIdOnDocuments(user.id, landlordId);
            });
          }
          return StreamBuilder<bool>(
            stream: _docService.isResubmitAllowedStream(user.id),
            builder: (context, resubmitSnap) {
              final resubmitAllowed = resubmitSnap.data ?? false;
              return StreamBuilder<List<UserDocumentModel>>(
                stream: _docService.getDocumentsByUser(user.id),
                builder: (context, snapshot) {
                  final docs = snapshot.data ?? [];
                  final byType = <UserDocumentType, List<UserDocumentModel>>{};
                  for (final t in allowedTypes) {
                    byType[t] = docs.where((d) => d.type == t).toList();
                  }

                  return ListView(
                    padding: const EdgeInsets.all(AppSizes.paddingMedium),
                    children: [
                      Text(
                        isCaretaker
                            ? 'Upload: Passport photo, National ID (front & back), UCE, UACE, and other relevant documents.'
                            : 'Upload: Passport photo, National ID (front & back), Former LC1 letter, and any other relevant document.',
                        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap "Add" to take a photo or choose from gallery. When done, tap "Submit to landlord". After submitting, documents are view-only unless your landlord allows resubmit.',
                        style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSizes.paddingLarge),
                      ...allowedTypes.map((type) {
                        final list = byType[type] ?? [];
                        final categorySubmitted = list.any((d) => d.submittedToLandlordAt != null);
                        final locked = categorySubmitted && !resubmitAllowed;
                        return _DocumentSection(
                          type: type,
                          documents: list,
                          locked: locked,
                          resubmitAllowed: resubmitAllowed,
                          onAdd: () => _showImageSourceChoice(context, user: user, type: type, ownerRole: ownerRole, landlordId: landlordId),
                          onDelete: (doc) => _deleteDoc(doc),
                        );
                      }),
                      if (docs.isNotEmpty) ...[
                        const SizedBox(height: AppSizes.paddingMedium),
                        const Divider(height: 24),
                        _SubmitToLandlordSection(
                          docs: docs,
                          resubmitAllowed: resubmitAllowed,
                          onSubmit: () => _submitToLandlord(context, user.id, landlordId),
                        ),
                      ],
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

class _DocumentSection extends StatelessWidget {
  final UserDocumentType type;
  final List<UserDocumentModel> documents;
  final bool locked;
  final bool resubmitAllowed;
  final VoidCallback onAdd;
  final void Function(UserDocumentModel) onDelete;

  const _DocumentSection({
    required this.type,
    required this.documents,
    required this.locked,
    required this.resubmitAllowed,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSizes.paddingMedium),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.paddingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    type.displayName,
                    style: AppTextStyles.heading3,
                  ),
                ),
                if (documents.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle, size: 16, color: AppColors.success),
                          const SizedBox(width: 4),
                          Text(
                            'Uploaded',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (!locked)
                  TextButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                    label: const Text('Add'),
                  ),
              ],
            ),
            if (documents.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No file uploaded',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              )
            else
              ...documents.map((doc) {
                final canDelete = !locked && (doc.submittedToLandlordAt == null || resubmitAllowed);
                return _DocumentTile(
                  doc: doc,
                  canDelete: canDelete,
                  onDelete: () => onDelete(doc),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  final UserDocumentModel doc;
  final bool canDelete;
  final VoidCallback onDelete;

  const _DocumentTile({required this.doc, required this.canDelete, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          doc.fileUrl,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: 56,
            height: 56,
            color: AppColors.textSecondary.withValues(alpha: 0.2),
            child: const Icon(Icons.broken_image_outlined),
          ),
        ),
      ),
      title: Text(
        doc.fileName,
        style: AppTextStyles.bodyMedium,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        _formatDate(doc.uploadedAt),
        style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
      trailing: canDelete
          ? IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              onPressed: onDelete,
            )
          : null,
      onTap: () {
        // Optional: open full-screen image or external browser
        showDialog(
          context: context,
          builder: (ctx) => Dialog(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.network(doc.fileUrl, fit: BoxFit.contain),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatDate(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }
}

class _SubmitToLandlordSection extends StatelessWidget {
  final List<UserDocumentModel> docs;
  final bool resubmitAllowed;
  final VoidCallback onSubmit;

  const _SubmitToLandlordSection({
    required this.docs,
    required this.resubmitAllowed,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final allSubmitted = docs.every((d) => d.submittedToLandlordAt != null);
    final canSubmit = docs.isNotEmpty && (!allSubmitted || resubmitAllowed);
    final latestSubmitted = docs
        .where((d) => d.submittedToLandlordAt != null)
        .map((d) => d.submittedToLandlordAt!)
        .fold<DateTime?>(null, (a, b) => a == null ? b : (a.isAfter(b) ? a : b));

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.paddingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (allSubmitted && latestSubmitted != null && !resubmitAllowed) ...[
              Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Submitted to landlord',
                          style: AppTextStyles.heading3.copyWith(color: AppColors.success),
                        ),
                        Text(
                          'On ${_formatDate(latestSubmitted)}',
                          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Documents are view-only. Ask your landlord to allow resubmit if you need to change them.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
              ),
            ] else if (allSubmitted && resubmitAllowed) ...[
              Text(
                'Landlord allowed one more submit',
                style: AppTextStyles.heading3,
              ),
              const SizedBox(height: 4),
              Text(
                'Update documents if needed, then submit again.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSizes.paddingMedium),
              ElevatedButton.icon(
                onPressed: onSubmit,
                icon: const Icon(Icons.send_outlined, size: 20),
                label: const Text('Submit to landlord'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ] else ...[
              Text(
                'Submit to landlord',
                style: AppTextStyles.heading3,
              ),
              const SizedBox(height: 4),
              Text(
                'Submit your uploaded documents so the landlord can view them under your profile.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSizes.paddingMedium),
              ElevatedButton.icon(
                onPressed: canSubmit ? onSubmit : null,
                icon: const Icon(Icons.send_outlined, size: 20),
                label: const Text('Submit to landlord'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }
}
