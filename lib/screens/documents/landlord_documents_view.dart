import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/caretaker_model.dart';
import '../../models/tenant_model.dart';
import '../../models/user_document_model.dart';
import '../../services/caretaker_service.dart';
import '../../services/property_service.dart';
import '../../services/tenant_service.dart';
import '../../services/user_document_service.dart';
import '../../utils/constants.dart';
import '../../utils/pdf_text.dart';

String _formatDocDate(DateTime d) =>
    '${d.day}/${d.month}/${d.year}';

enum _LandlordDocCategory { all, tenant, caretaker }

class _PersonDocMeta {
  final String? propertyId;
  final String propertyName;
  final String personName;
  final String ownerRole;

  const _PersonDocMeta({
    required this.propertyId,
    required this.propertyName,
    required this.personName,
    required this.ownerRole,
  });
}

/// Tenants/caretakers under this landlord only — avoids `users/{uid}` reads (denied for landlords).
class _LandlordPersonDirectory {
  _LandlordPersonDirectory._({
    required this.tenantByUserId,
    required this.tenantByDocId,
    required this.caretakerByUserId,
    required this.caretakerByDocId,
  });

  final Map<String, TenantModel> tenantByUserId;
  final Map<String, TenantModel> tenantByDocId;
  final Map<String, CaretakerModel> caretakerByUserId;
  final Map<String, CaretakerModel> caretakerByDocId;

  factory _LandlordPersonDirectory.fromLists(
    List<TenantModel> tenants,
    List<CaretakerModel> caretakers,
  ) {
    final tUid = <String, TenantModel>{};
    final tDid = <String, TenantModel>{};
    for (final t in tenants) {
      tDid[t.id] = t;
      final uid = t.userId.trim();
      if (uid.isNotEmpty) tUid[uid] = t;
    }
    final cUid = <String, CaretakerModel>{};
    final cDid = <String, CaretakerModel>{};
    for (final c in caretakers) {
      cDid[c.id] = c;
      final uid = (c.userId ?? '').trim();
      if (uid.isNotEmpty) cUid[uid] = c;
    }
    return _LandlordPersonDirectory._(
      tenantByUserId: tUid,
      tenantByDocId: tDid,
      caretakerByUserId: cUid,
      caretakerByDocId: cDid,
    );
  }

  static _LandlordPersonDirectory empty() => _LandlordPersonDirectory._(
        tenantByUserId: {},
        tenantByDocId: {},
        caretakerByUserId: {},
        caretakerByDocId: {},
      );

  TenantModel? resolveTenant(String rawId) {
    final id = rawId.trim();
    if (id.isEmpty) return null;
    return tenantByUserId[id] ?? tenantByDocId[id];
  }

  CaretakerModel? resolveCaretaker(String rawId) {
    final id = rawId.trim();
    if (id.isEmpty) return null;
    return caretakerByUserId[id] ?? caretakerByDocId[id];
  }
}

/// Landlord view: documents grouped by role (tenant/caretaker) and property, with search and print.
class LandlordDocumentsView extends StatefulWidget {
  final String landlordId;
  final UserDocumentService docService;

  const LandlordDocumentsView({
    super.key,
    required this.landlordId,
    required this.docService,
  });

  @override
  State<LandlordDocumentsView> createState() => _LandlordDocumentsViewState();
}

class _LandlordDocumentsViewState extends State<LandlordDocumentsView> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  _LandlordDocCategory _category = _LandlordDocCategory.all;
  String? _propertyFilterId;

  final Map<String, _PersonDocMeta> _meta = {};
  final Set<String> _metaLoading = {};

  final _tenantService = TenantService();
  final _caretakerService = CaretakerService();
  final _propertyService = PropertyService();
  final _firestore = FirebaseFirestore.instance;
  bool _backfillingNames = false;

  _LandlordPersonDirectory? _personDirectory;
  Future<void>? _personDirectoryFuture;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _ensurePersonDirectoryLoaded() async {
    final lid = widget.landlordId.trim();
    if (lid.isEmpty) {
      _personDirectory ??= _LandlordPersonDirectory.empty();
      return;
    }
    if (_personDirectory != null) return;
    _personDirectoryFuture ??= _loadPersonDirectory(lid);
    await _personDirectoryFuture;
  }

  Future<void> _loadPersonDirectory(String landlordId) async {
    try {
      final tenants =
          await _tenantService.getAllTenantsForLandlordOnce(landlordId);
      final caretakers =
          await _caretakerService.getCaretakersByLandlordOnce(landlordId);
      _personDirectory = _LandlordPersonDirectory.fromLists(tenants, caretakers);
    } catch (e, st) {
      debugPrint('LandlordDocumentsView: person directory failed: $e\n$st');
      _personDirectory = _LandlordPersonDirectory.empty();
    }
  }

  Future<void> _ensureMeta(List<UserDocumentModel> docs) async {
    await _ensurePersonDirectoryLoaded();
    final ids = <String>{};
    for (final d in docs) {
      ids.add(d.userId);
    }
    final toLoad = ids.where((id) => !_meta.containsKey(id) && !_metaLoading.contains(id)).toList();
    if (toLoad.isEmpty) return;
    setState(() {
      for (final id in toLoad) {
        _metaLoading.add(id);
      }
    });
    await Future.wait(toLoad.map((userId) async {
      try {
        final doc = docs.firstWhere((d) => d.userId == userId);
        final meta = await _resolveMeta(doc);
        if (!mounted) return;
        setState(() {
          _meta[userId] = meta;
          _metaLoading.remove(userId);
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _meta[userId] = _PersonDocMeta(
            propertyId: null,
            propertyName: '-',
            personName: userId.length > 10 ? '${userId.substring(0, 10)}…' : userId,
            ownerRole: 'tenant',
          );
          _metaLoading.remove(userId);
        });
      }
    }));
  }

  Future<_PersonDocMeta?> _resolveMetaFromDirectory(UserDocumentModel doc) async {
    final dir = _personDirectory;
    if (dir == null) return null;
    final uid = doc.userId.trim();
    if (uid.isEmpty) return null;

    CaretakerModel? c;
    TenantModel? t;
    if (doc.ownerRole == 'caretaker') {
      c = dir.resolveCaretaker(uid);
      t = c == null ? dir.resolveTenant(uid) : null;
    } else {
      t = dir.resolveTenant(uid);
      c = t == null ? dir.resolveCaretaker(uid) : null;
    }
    if (c != null) return _metaFromCaretakerModel(doc, c);
    if (t != null) return _metaFromTenantModel(doc, t);
    return null;
  }

  Future<_PersonDocMeta> _metaFromTenantModel(
    UserDocumentModel doc,
    TenantModel t,
  ) async {
    final pid = (doc.propertyId != null && doc.propertyId!.trim().isNotEmpty)
        ? doc.propertyId!.trim()
        : t.propertyId.trim();
    final prop =
        pid.isNotEmpty ? await _propertyService.getPropertyById(pid) : null;
    final name = prop?.name ?? t.archivedPropertyName ?? '-';
    final personName =
        (t.additionalInfo?['fullName'] as String?)?.trim().isNotEmpty == true
            ? (t.additionalInfo!['fullName'] as String).trim()
            : (doc.ownerName?.trim().isNotEmpty == true
                ? doc.ownerName!.trim()
                : (t.tenantEmail ?? 'Tenant'));
    return _PersonDocMeta(
      propertyId: pid.isNotEmpty ? pid : null,
      propertyName: name,
      personName: personName,
      ownerRole: 'tenant',
    );
  }

  Future<_PersonDocMeta> _metaFromCaretakerModel(
    UserDocumentModel doc,
    CaretakerModel c,
  ) async {
    final pid = (doc.propertyId != null && doc.propertyId!.trim().isNotEmpty)
        ? doc.propertyId!.trim()
        : c.propertyId.trim();
    final prop =
        pid.isNotEmpty ? await _propertyService.getPropertyById(pid) : null;
    final name = prop?.name ?? c.archivedPropertyName ?? '-';
    final personName = c.fullName.trim().isNotEmpty
        ? c.fullName.trim()
        : (doc.ownerName?.trim().isNotEmpty == true
            ? doc.ownerName!.trim()
            : 'Caretaker');
    return _PersonDocMeta(
      propertyId: pid.isNotEmpty ? pid : null,
      propertyName: name,
      personName: personName,
      ownerRole: 'caretaker',
    );
  }

  Future<_PersonDocMeta> _resolveMeta(UserDocumentModel doc) async {
    final uid = doc.userId;
    final lid = widget.landlordId.trim();

    final fromDir = await _resolveMetaFromDirectory(doc);
    if (fromDir != null) return fromDir;

    if (doc.ownerRole == 'caretaker') {
      final c = lid.isNotEmpty
          ? await _caretakerService.getCaretakerByUserIdForLandlord(uid, lid)
          : await _caretakerService.getCaretakerByUserId(uid);
      if (c != null) {
        return _metaFromCaretakerModel(doc, c);
      }
    } else {
      final t = lid.isNotEmpty
          ? await _tenantService.getTenantByUserIdForLandlord(uid, lid)
          : await _tenantService.getTenantByUserId(uid);
      if (t != null) {
        return _metaFromTenantModel(doc, t);
      }
    }
    // Legacy fallback: some older docs stored tenant/caretaker document id in userId.
    final byRecordId = await _resolveMetaByRecordId(doc);
    if (byRecordId != null) return byRecordId;

    // `users/{uid}` is not readable for landlords — skip email bridge.
    if (lid.isEmpty) {
      final byEmail = await _resolveMetaByUserEmail(doc);
      if (byEmail != null) return byEmail;
    }

    return _PersonDocMeta(
      propertyId: doc.propertyId,
      propertyName: '-',
      personName: await _fallbackPersonName(doc),
      ownerRole: doc.ownerRole,
    );
  }

  Future<_PersonDocMeta?> _resolveMetaByRecordId(UserDocumentModel doc) async {
    final id = doc.userId.trim();
    if (id.isEmpty) return null;
    try {
      // Try as tenant document id first.
      final t = await _tenantService.getTenantById(id);
      if (t != null) {
        final pid = (doc.propertyId != null && doc.propertyId!.trim().isNotEmpty)
            ? doc.propertyId!.trim()
            : t.propertyId.trim();
        final prop =
            pid.isNotEmpty ? await _propertyService.getPropertyById(pid) : null;
        final propertyName = prop?.name ?? t.archivedPropertyName ?? '-';
        final fn = (t.additionalInfo?['fullName'] as String?)?.trim();
        final personName = (fn != null && fn.isNotEmpty)
            ? fn
            : (doc.ownerName?.trim().isNotEmpty == true
                ? doc.ownerName!.trim()
                : (t.tenantEmail?.split('@').first ?? 'Tenant'));
        return _PersonDocMeta(
          propertyId: pid.isNotEmpty ? pid : null,
          propertyName: propertyName,
          personName: personName,
          ownerRole: 'tenant',
        );
      }

      // Then as caretaker document id.
      final c = await _caretakerService.getCaretakerById(id);
      if (c != null) {
        final pid = (doc.propertyId != null && doc.propertyId!.trim().isNotEmpty)
            ? doc.propertyId!.trim()
            : c.propertyId.trim();
        final prop =
            pid.isNotEmpty ? await _propertyService.getPropertyById(pid) : null;
        final propertyName = prop?.name ?? c.archivedPropertyName ?? '-';
        final personName = c.fullName.trim().isNotEmpty
            ? c.fullName.trim()
            : (doc.ownerName?.trim().isNotEmpty == true
                ? doc.ownerName!.trim()
                : 'Caretaker');
        return _PersonDocMeta(
          propertyId: pid.isNotEmpty ? pid : null,
          propertyName: propertyName,
          personName: personName,
          ownerRole: 'caretaker',
        );
      }
    } catch (_) {
      // fall through
    }
    return null;
  }

  Future<_PersonDocMeta?> _resolveMetaByUserEmail(UserDocumentModel doc) async {
    if (widget.landlordId.trim().isNotEmpty) return null;
    try {
      final u = await _firestore.collection('users').doc(doc.userId).get();
      final email = (u.data()?['email'] as String?)?.trim().toLowerCase();
      if (email == null || email.isEmpty) return null;

      if (doc.ownerRole == 'caretaker') {
        final c = await _caretakerService.getCaretakerByEmail(email);
        if (c != null) {
          final pid = (doc.propertyId != null && doc.propertyId!.trim().isNotEmpty)
              ? doc.propertyId!.trim()
              : c.propertyId.trim();
          final prop =
              pid.isNotEmpty ? await _propertyService.getPropertyById(pid) : null;
          final propertyName = prop?.name ?? c.archivedPropertyName ?? '-';
          final personName = c.fullName.trim().isNotEmpty
              ? c.fullName.trim()
              : (doc.ownerName?.trim().isNotEmpty == true
                  ? doc.ownerName!.trim()
                  : email.split('@').first);
          return _PersonDocMeta(
            propertyId: pid.isNotEmpty ? pid : null,
            propertyName: propertyName,
            personName: personName,
            ownerRole: 'caretaker',
          );
        }
      } else {
        final t = await _tenantService.getTenantByEmail(email);
        if (t != null) {
          final pid = (doc.propertyId != null && doc.propertyId!.trim().isNotEmpty)
              ? doc.propertyId!.trim()
              : t.propertyId.trim();
          final prop =
              pid.isNotEmpty ? await _propertyService.getPropertyById(pid) : null;
          final propertyName = prop?.name ?? t.archivedPropertyName ?? '-';
          final fn = (t.additionalInfo?['fullName'] as String?)?.trim();
          final personName = (fn != null && fn.isNotEmpty)
              ? fn
              : (doc.ownerName?.trim().isNotEmpty == true
                  ? doc.ownerName!.trim()
                  : (t.tenantEmail?.split('@').first ?? email.split('@').first));
          return _PersonDocMeta(
            propertyId: pid.isNotEmpty ? pid : null,
            propertyName: propertyName,
            personName: personName,
            ownerRole: 'tenant',
          );
        }
      }
    } catch (_) {
      // fall through
    }
    return null;
  }

  Future<String> _fallbackPersonName(UserDocumentModel doc) async {
    final fromDoc = doc.ownerName?.trim();
    if (fromDoc != null && fromDoc.isNotEmpty) return fromDoc;
    if (widget.landlordId.trim().isEmpty) {
      try {
        final u = await _firestore.collection('users').doc(doc.userId).get();
        final name = (u.data()?['fullName'] as String?)?.trim();
        if (name != null && name.isNotEmpty) return name;
      } catch (_) {
        // Fallback below
      }
    }
    return doc.userId.length > 10 ? '${doc.userId.substring(0, 10)}…' : doc.userId;
  }

  List<UserDocumentModel> _applyFilters(List<UserDocumentModel> docs) {
    var list = List<UserDocumentModel>.from(docs);
    switch (_category) {
      case _LandlordDocCategory.all:
        break;
      case _LandlordDocCategory.tenant:
        list = list.where((d) => d.ownerRole != 'caretaker').toList();
        break;
      case _LandlordDocCategory.caretaker:
        list = list.where((d) => d.ownerRole == 'caretaker').toList();
        break;
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((d) {
        if (d.type.displayName.toLowerCase().contains(q) ||
            d.fileName.toLowerCase().contains(q)) {
          return true;
        }
        final m = _meta[d.userId];
        if (m == null) return d.userId.toLowerCase().contains(q);
        return m.personName.toLowerCase().contains(q) ||
            m.propertyName.toLowerCase().contains(q);
      }).toList();
    }
    if (_propertyFilterId != null && _propertyFilterId!.isNotEmpty) {
      list = list.where((d) {
        final resolved =
            _meta[d.userId]?.propertyId ?? d.propertyId?.trim();
        return resolved == _propertyFilterId;
      }).toList();
    }
    list.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
    return list;
  }

  List<MapEntry<String, String>> _propertyOptions(List<UserDocumentModel> docs) {
    final map = <String, String>{};
    for (final d in docs) {
      final id = (_meta[d.userId]?.propertyId ?? d.propertyId)?.trim();
      if (id == null || id.isEmpty) continue;
      final name = _meta[d.userId]?.propertyName;
      if (name != null && name.isNotEmpty) {
        map[id] = name;
      } else if (!map.containsKey(id)) {
        map[id] = 'Loading…';
      }
    }
    final entries = map.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return entries;
  }

  Future<void> _printRegister(List<UserDocumentModel> filtered) async {
    final rows = <List<String>>[];
    for (final d in filtered) {
      final m = _meta[d.userId];
      rows.add([
        d.ownerRole == 'caretaker' ? 'Caretaker' : 'Tenant',
        m?.propertyName ?? '-',
        m?.personName ?? '-',
        d.type.displayName,
        _formatDocDate(d.uploadedAt),
        d.submittedToLandlordAt != null ? _formatDocDate(d.submittedToLandlordAt!) : '-',
      ]);
    }
    final pdf = pw.Document();
    final dateStr = DateFormat.yMMMd().add_jm().format(DateTime.now());
    const headers = [
      'Role',
      'Property',
      'Person',
      'Document',
      'Uploaded',
      'Submitted',
    ];
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          pw.Text(
            'Documents register',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(pdfSafe('Landlord: ${widget.landlordId}'), style: const pw.TextStyle(fontSize: 10)),
          pw.Text(pdfSafe('Generated: $dateStr'), style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.9),
              1: const pw.FlexColumnWidth(1.4),
              2: const pw.FlexColumnWidth(1.3),
              3: const pw.FlexColumnWidth(1.4),
              4: const pw.FlexColumnWidth(0.85),
              5: const pw.FlexColumnWidth(0.85),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                children: headers
                    .map(
                      (h) => pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          pdfSafe(h),
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...rows.map(
                (row) => pw.TableRow(
                  children: row
                      .map(
                        (c) => pw.Padding(
                          padding: const pw.EdgeInsets.all(4),
                          child: pw.Text(pdfSafe(c), style: const pw.TextStyle(fontSize: 7)),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => pdf.save());
  }

  Future<void> _runOwnerNameBackfill() async {
    if (_backfillingNames) return;
    setState(() => _backfillingNames = true);
    try {
      final updated = await widget.docService.backfillOwnerNamesForLandlord(
        widget.landlordId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backfill complete: $updated document(s) updated')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backfill failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _backfillingNames = false);
      }
    }
  }

  Future<void> _printPersonDocuments(
    String personName,
    String propertyName,
    String ownerRole,
    List<UserDocumentModel> docs,
  ) async {
    final rows = docs
        .map(
          (d) => [
            d.type.displayName,
            d.fileName,
            _formatDocDate(d.uploadedAt),
            d.submittedToLandlordAt != null
                ? _formatDocDate(d.submittedToLandlordAt!)
                : '-',
          ],
        )
        .toList();
    final pdf = pw.Document();
    final dateStr = DateFormat.yMMMd().add_jm().format(DateTime.now());
    const headers = ['Document', 'File', 'Uploaded', 'Submitted'];
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Text(
            'Person documents',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(pdfSafe('Name: $personName'), style: const pw.TextStyle(fontSize: 10)),
          pw.Text(pdfSafe('Role: ${ownerRole == 'caretaker' ? 'Caretaker' : 'Tenant'}'),
              style: const pw.TextStyle(fontSize: 10)),
          pw.Text(pdfSafe('Property: $propertyName'),
              style: const pw.TextStyle(fontSize: 10)),
          pw.Text(pdfSafe('Generated: $dateStr'), style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.3),
              1: const pw.FlexColumnWidth(1.6),
              2: const pw.FlexColumnWidth(0.9),
              3: const pw.FlexColumnWidth(0.9),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                children: headers
                    .map(
                      (h) => pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          pdfSafe(h),
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...rows.map(
                (row) => pw.TableRow(
                  children: row
                      .map(
                        (c) => pw.Padding(
                          padding: const pw.EdgeInsets.all(4),
                          child: pw.Text(pdfSafe(c), style: const pw.TextStyle(fontSize: 7)),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserDocumentModel>>(
      stream: widget.docService.getDocumentsByLandlord(widget.landlordId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load documents: ${snapshot.error}',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
              ),
            ),
          );
        }
        final docs = snapshot.data ?? [];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _ensureMeta(docs);
        });

        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.paddingLarge),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_open_outlined,
                      size: 80, color: AppColors.textSecondary),
                  const SizedBox(height: AppSizes.paddingMedium),
                  Text(
                    'No documents yet',
                    style: AppTextStyles.heading3.copyWith(
                        color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSizes.paddingSmall),
                  Text(
                    'When tenants and caretakers upload documents and link your account, '
                    'they appear here grouped by property.',
                    style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        final filtered = _applyFilters(docs);
        final props = _propertyOptions(docs);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by name, property, or document type…',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  isDense: true,
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                          },
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    label: const Text('All'),
                    selected: _category == _LandlordDocCategory.all,
                    onSelected: (_) =>
                        setState(() => _category = _LandlordDocCategory.all),
                  ),
                  FilterChip(
                    label: const Text('Tenants'),
                    selected: _category == _LandlordDocCategory.tenant,
                    onSelected: (_) =>
                        setState(() => _category = _LandlordDocCategory.tenant),
                  ),
                  FilterChip(
                    label: const Text('Caretakers'),
                    selected: _category == _LandlordDocCategory.caretaker,
                    onSelected: (_) =>
                        setState(() => _category = _LandlordDocCategory.caretaker),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String?>(
                    value: _propertyFilterId,
                    hint: const Text('All properties'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All properties'),
                      ),
                      ...props.map(
                        (e) => DropdownMenuItem<String?>(
                          value: e.key,
                          child: Text(
                            e.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _propertyFilterId = v),
                  ),
                  IconButton(
                    icon: const Icon(Icons.print_outlined),
                    tooltip: 'Print list',
                    onPressed: filtered.isEmpty
                        ? null
                        : () => _printRegister(filtered),
                  ),
                  IconButton(
                    icon: _backfillingNames
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.manage_accounts_outlined),
                    tooltip: 'Backfill missing names',
                    onPressed: _backfillingNames ? null : _runOwnerNameBackfill,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                '${filtered.length} of ${docs.length} document(s) • '
                '${_metaLoading.isEmpty ? '' : 'Loading names… '} '
                'tap a row to preview',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No documents match your filters.',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: _buildGroupedSections(filtered),
                    ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildGroupedSections(List<UserDocumentModel> filtered) {
    final tenants =
        filtered.where((d) => d.ownerRole != 'caretaker').toList();
    final caretakers =
        filtered.where((d) => d.ownerRole == 'caretaker').toList();
    final children = <Widget>[];

    if (tenants.isNotEmpty) {
      children.add(_sectionTitle('Tenants'));
      children.addAll(_buildPropertyGroups(tenants));
    }
    if (caretakers.isNotEmpty) {
      children.add(_sectionTitle('Caretakers'));
      children.addAll(_buildPropertyGroups(caretakers));
    }
    return children;
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(
        title,
        style: AppTextStyles.heading3.copyWith(color: AppColors.primary),
      ),
    );
  }

  List<Widget> _buildPropertyGroups(List<UserDocumentModel> docs) {
    final byProp = <String, List<UserDocumentModel>>{};
    for (final d in docs) {
      final raw = _meta[d.userId]?.propertyId ?? d.propertyId?.trim();
      final pid = raw ?? '';
      final key = pid.isEmpty ? '_unknown' : pid;
      byProp.putIfAbsent(key, () => []).add(d);
    }
    final keys = byProp.keys.toList()
      ..sort((a, b) {
        final nameA = a == '_unknown'
            ? 'Unknown property'
            : (_meta[byProp[a]!.first.userId]?.propertyName ?? a);
        final nameB = b == '_unknown'
            ? 'Unknown property'
            : (_meta[byProp[b]!.first.userId]?.propertyName ?? b);
        return nameA.toLowerCase().compareTo(nameB.toLowerCase());
      });

    final widgets = <Widget>[];
    for (final key in keys) {
      final list = byProp[key]!;
      final propName = key == '_unknown'
          ? 'Unknown property'
          : (_meta[list.first.userId]?.propertyName ?? key);
      widgets.add(
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ExpansionTile(
            initiallyExpanded: true,
            title: Text(
              propName,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${_groupedUserCount(list)} person(s) • ${list.length} file(s)',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            children: _buildPersonTiles(list),
          ),
        ),
      );
    }
    return widgets;
  }

  int _groupedUserCount(List<UserDocumentModel> docs) {
    final ids = <String>{};
    for (final d in docs) {
      ids.add(d.userId);
    }
    return ids.length;
  }

  List<Widget> _buildPersonTiles(List<UserDocumentModel> docs) {
    final byUser = <String, List<UserDocumentModel>>{};
    for (final d in docs) {
      byUser.putIfAbsent(d.userId, () => []).add(d);
    }
    final uids = byUser.keys.toList()
      ..sort((a, b) {
        final na = _meta[a]?.personName ?? a;
        final nb = _meta[b]?.personName ?? b;
        return na.toLowerCase().compareTo(nb.toLowerCase());
      });

    final tiles = <Widget>[];
    for (final uid in uids) {
      final list = byUser[uid]!;
      list.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
      final person = _meta[uid]?.personName ?? (uid.length > 8 ? '${uid.substring(0, 8)}…' : uid);
      final propertyName = _meta[uid]?.propertyName ?? '—';
      final ownerRole = _meta[uid]?.ownerRole ?? list.first.ownerRole;
      tiles.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: Card(
            elevation: 0,
            color: AppColors.surface,
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 10),
              childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
              title: Text(
                person,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${list.length} file(s) • tap to view',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.print_outlined),
                tooltip: 'Print this person\'s documents',
                onPressed: () => _printPersonDocuments(
                  person,
                  propertyName,
                  ownerRole,
                  list,
                ),
              ),
              children: list.map((doc) => _docTile(doc)).toList(),
            ),
          ),
        ),
      );
    }
    return tiles;
  }

  Widget _docTile(UserDocumentModel doc) {
    final m = _meta[doc.userId];
    final loading = _metaLoading.contains(doc.userId);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      elevation: 0,
      color: AppColors.surface,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            doc.fileUrl,
            width: 52,
            height: 52,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 52,
              height: 52,
              color: AppColors.textSecondary.withValues(alpha: 0.2),
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
        title: Text(
          doc.type.displayName,
          style: AppTextStyles.bodyMedium,
        ),
        subtitle: Text(
          [
            if (loading) 'Loading…',
            if (!loading && m != null) m.propertyName,
            'Uploaded ${_formatDocDate(doc.uploadedAt)}',
            if (doc.submittedToLandlordAt != null)
              'Submitted ${_formatDocDate(doc.submittedToLandlordAt!)}',
          ].where((s) => s.isNotEmpty).join(' • '),
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        trailing: const Icon(Icons.visibility_outlined),
        onTap: () {
          showDialog<void>(
            context: context,
            builder: (ctx) => Dialog(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Image.network(
                        doc.fileUrl,
                        fit: BoxFit.contain,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
