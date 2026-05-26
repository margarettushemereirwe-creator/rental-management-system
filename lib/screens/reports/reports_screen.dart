import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../models/payment_model.dart';
import '../../models/property_model.dart';
import '../../models/tenant_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/caretaker_service.dart';
import '../../services/payment_service.dart';
import '../../services/property_service.dart';
import '../../services/reports_service.dart';
import '../../services/tenant_service.dart';
import '../../utils/app_bar_leading.dart';
import '../../utils/constants.dart';
import '../../utils/pdf_text.dart';

/// Financial reports for landlords (per-property or all) and caretakers (assigned property).
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _paymentService = PaymentService();
  final _propertyService = PropertyService();
  final _tenantService = TenantService();
  final _caretakerService = CaretakerService();

  List<PropertyModel>? _properties;
  List<TenantModel>? _tenants;
  List<PaymentModel>? _payments;
  String? _error;
  bool _loading = true;

  /// `null` = all properties (landlord only).
  String? _selectedPropertyId;
  ReportCollectionGranularity _granularity = ReportCollectionGranularity.month;
  DateTime _day = DateTime.now();
  int _month = DateTime.now().month;
  int _year = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  Future<void> _reload() async {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (user.role == UserRole.caretaker) {
        final caretaker = await _caretakerService.getCaretakerByUserId(user.id);
        if (caretaker == null || caretaker.propertyId.isEmpty) {
          setState(() {
            _properties = [];
            _tenants = [];
            _payments = [];
            _loading = false;
          });
          return;
        }
        final prop = await _propertyService.getPropertyById(caretaker.propertyId);
        _properties = prop != null ? [prop] : [];
        _tenants = await _tenantService.getActiveTenantsForPropertyOnce(
          caretaker.propertyId,
        );
        _payments = await _paymentService.getPaymentsForPropertyIdsOnce(
          [caretaker.propertyId],
        );
      } else if (user.role == UserRole.landlord) {
        final props =
            await _propertyService.getPropertiesByLandlordOnce(user.id);
        _properties = props;
        final ids = _selectedPropertyId == null
            ? props.map((p) => p.id).toList()
            : [_selectedPropertyId!];
        if (ids.isEmpty) {
          _tenants = [];
          _payments = [];
        } else {
          _tenants = _selectedPropertyId == null
              ? await _tenantService.getActiveTenantsForLandlordOnce(user.id)
              : await _tenantService.getActiveTenantsForPropertyOnce(
                  _selectedPropertyId!,
                  landlordId: user.id,
                );
          _payments = await _paymentService.getPaymentsForPropertyIdsOnce(ids);
        }
      } else {
        throw 'Reports are only available for landlords and caretakers.';
      }
    } catch (e) {
      _error = e.toString();
      _properties ??= [];
      _tenants ??= [];
      _payments ??= [];
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  ReportDateRange get _range => ReportsService.rangeForGranularity(
        granularity: _granularity,
        day: _day,
        calendarMonth: _month,
        calendarYear: _year,
      );

  Map<String, String> get _propertyNames {
    final m = <String, String>{};
    for (final p in _properties ?? []) {
      m[p.id] = p.name;
    }
    return m;
  }

  List<TenantBalanceRow> get _tenantRows {
    if (_tenants == null || _payments == null) return [];
    return ReportsService.buildTenantRows(
      tenants: _tenants!,
      allPayments: _payments!,
      propertyNameById: _propertyNames,
    );
  }

  List<TenantBalanceRow> get _paidUp =>
      _tenantRows.where((r) => r.outstanding <= 0.009).toList();

  List<TenantBalanceRow> get _defaulters =>
      _tenantRows.where((r) => r.outstanding > 0.009).toList();

  double get _collectedInPeriod {
    if (_payments == null) return 0;
    return ReportsService.collectedInRange(_payments!, _range);
  }

  double get _totalOwed =>
      _tenantRows.fold<double>(0, (s, r) => s + r.outstanding);

  List<PropertyFinancialRow> get _propertyBreakdown {
    if (_properties == null || _tenants == null || _payments == null) {
      return [];
    }
    return ReportsService.perPropertyBreakdown(
      propertiesInScope: _properties!,
      tenantsInScope: _tenants!,
      allPaymentsInScope: _payments!,
      range: _range,
    );
  }

  Future<void> _printOrShare() async {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;

    // Landlords and caretakers (the only roles on this screen) choose tenant tables.
    final picked = await _pickPdfTenantSection();
    if (!mounted) return;
    if (picked == null) return;
    final section = picked;

    final rangeLabel = ReportsService.formatRangeLabel(_range, _granularity);
    final scopeLabel = _scopeDescription(user);

    final bytes = await _buildPdf(
      user: user,
      tenantSection: section,
      rangeLabel: rangeLabel,
      scopeLabel: scopeLabel,
      collected: _collectedInPeriod,
      totalOwed: _totalOwed,
      paidUp: _paidUp,
      defaulters: _defaulters,
      propertyRows: _propertyBreakdown,
    );

    final filename =
        'mrms-reports-${DateFormat('yyyyMMdd-HHmm').format(DateTime.now())}.pdf';

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.print),
              title: const Text('Print'),
              onTap: () async {
                Navigator.pop(ctx);
                await Printing.layoutPdf(
                  onLayout: (_) async => bytes,
                  name: filename,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Share PDF'),
              onTap: () async {
                Navigator.pop(ctx);
                await Printing.sharePdf(bytes: bytes, filename: filename);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Landlord or caretaker chooses which tenant tables appear in the PDF.
  Future<ReportTenantPdfSection?> _pickPdfTenantSection() {
    return showDialog<ReportTenantPdfSection>(
      context: context,
      builder: (ctx) {
        var mode = ReportTenantPdfSection.both;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Include in PDF'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Choose which tenant tables to include. Summary and '
                      '"By property" are always included (same as on screen).\n\n'
                      'Applies to landlords and caretakers.',
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    RadioListTile<ReportTenantPdfSection>(
                      title: const Text('Both — paid up & defaulters'),
                      value: ReportTenantPdfSection.both,
                      groupValue: mode,
                      onChanged: (v) {
                        if (v != null) setState(() => mode = v);
                      },
                    ),
                    RadioListTile<ReportTenantPdfSection>(
                      title: const Text('Paid up only (zero outstanding)'),
                      value: ReportTenantPdfSection.paidUpOnly,
                      groupValue: mode,
                      onChanged: (v) {
                        if (v != null) setState(() => mode = v);
                      },
                    ),
                    RadioListTile<ReportTenantPdfSection>(
                      title: const Text('Defaulters only'),
                      value: ReportTenantPdfSection.defaultersOnly,
                      groupValue: mode,
                      onChanged: (v) {
                        if (v != null) setState(() => mode = v);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, mode),
                  child: const Text('Continue'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static String _pdfTenantSectionLabel(ReportTenantPdfSection s) {
    switch (s) {
      case ReportTenantPdfSection.both:
        return 'Paid up & defaulters';
      case ReportTenantPdfSection.paidUpOnly:
        return 'Paid up only';
      case ReportTenantPdfSection.defaultersOnly:
        return 'Defaulters only';
    }
  }

  String _scopeDescription(UserModel user) {
    if (user.role == UserRole.caretaker) {
      final n = _properties?.isNotEmpty == true ? _properties!.first.name : '—';
      return 'Caretaker - $n';
    }
    if (_selectedPropertyId == null) {
      return 'All properties (${_properties?.length ?? 0})';
    }
    final name = _propertyNames[_selectedPropertyId!] ?? 'Property';
    return name;
  }

  Future<Uint8List> _buildPdf({
    required UserModel user,
    required ReportTenantPdfSection tenantSection,
    required String rangeLabel,
    required String scopeLabel,
    required double collected,
    required double totalOwed,
    required List<TenantBalanceRow> paidUp,
    required List<TenantBalanceRow> defaulters,
    required List<PropertyFinancialRow> propertyRows,
  }) async {
    final title = _granularity == ReportCollectionGranularity.day
        ? 'Daily'
        : _granularity == ReportCollectionGranularity.month
            ? 'Monthly'
            : 'Annual';

    final includePaidUp = tenantSection == ReportTenantPdfSection.both ||
        tenantSection == ReportTenantPdfSection.paidUpOnly;
    final includeDefaulters = tenantSection == ReportTenantPdfSection.both ||
        tenantSection == ReportTenantPdfSection.defaultersOnly;

    pw.Widget tableFromRows(
      List<List<String>> rows, {
      required List<String> headers,
    }) {
      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(2.2),
          1: const pw.FlexColumnWidth(1),
          2: const pw.FlexColumnWidth(1.6),
          3: const pw.FlexColumnWidth(1.2),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: headers
                .map(
                  (h) => pw.Padding(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Text(
                      pdfSafe(h),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 9,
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
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text(pdfSafe(c), style: const pw.TextStyle(fontSize: 9)),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      );
    }

    pw.Widget defaultersTable(List<TenantBalanceRow> rows) {
      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(2),
          1: const pw.FlexColumnWidth(0.75),
          2: const pw.FlexColumnWidth(1.35),
          3: const pw.FlexColumnWidth(0.7),
          4: const pw.FlexColumnWidth(1.1),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              'Tenant',
              'Unit',
              'Property',
              'Months owed',
              'Amount (UGX)',
            ]
                .map(
                  (h) => pw.Padding(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Text(
                      pdfSafe(h),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 9,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          ...rows.map(
            (r) => pw.TableRow(
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(pdfSafe(r.displayName),
                      style: const pw.TextStyle(fontSize: 9)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(pdfSafe(r.unitNumber),
                      style: const pw.TextStyle(fontSize: 9)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(pdfSafe(r.propertyName),
                      style: const pw.TextStyle(fontSize: 9)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(pdfSafe('${r.monthsOwed}'),
                      style: const pw.TextStyle(fontSize: 9)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Text(pdfSafe(r.outstanding.toStringAsFixed(0)),
                      style: const pw.TextStyle(fontSize: 9)),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            pdfSafe('MRMS - Financial report'),
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Generated ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 12),
          pw.Text(pdfSafe('User: ${user.fullName} (${user.role.displayName})'),
              style: const pw.TextStyle(fontSize: 10)),
          pw.Text(pdfSafe('Scope: $scopeLabel'), style: const pw.TextStyle(fontSize: 10)),
          pw.Text(
            pdfSafe('$title period: $rangeLabel'),
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            pdfSafe('Tenant tables in PDF: ${_pdfTenantSectionLabel(tenantSection)}'),
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Summary',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            pdfSafe('- Collected in period: ${collected.toStringAsFixed(0)} UGX'),
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            pdfSafe('- Total outstanding (tenants): ${totalOwed.toStringAsFixed(0)} UGX'),
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            pdfSafe('- Paid up (zero balance): ${paidUp.length}'),
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            pdfSafe('- Defaulters: ${defaulters.length}'),
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 16),
          if (includePaidUp) ...[
            pw.Text(
              'Tenants — paid up (zero outstanding)',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            if (paidUp.isEmpty)
              pw.Text('None', style: const pw.TextStyle(fontSize: 9))
            else
              tableFromRows(
                paidUp
                    .map(
                      (r) => [
                        r.displayName,
                        r.unitNumber,
                        r.propertyName,
                        r.outstanding.toStringAsFixed(0),
                      ],
                    )
                    .toList(),
                headers: const ['Tenant', 'Unit', 'Property', 'Outstanding'],
              ),
            pw.SizedBox(height: 16),
          ],
          if (includeDefaulters) ...[
            pw.Text(
              'Tenants — defaulters',
              style:
                  pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            if (defaulters.isEmpty)
              pw.Text('None', style: const pw.TextStyle(fontSize: 9))
            else
              defaultersTable(defaulters),
            pw.SizedBox(height: 16),
          ],
          pw.Text(
            'By property',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(1.2),
              2: const pw.FlexColumnWidth(1.2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                children: ['Property', 'Collected (period)', 'Owed by tenants']
                    .map(
                      (h) => pw.Padding(
                        padding: const pw.EdgeInsets.all(6),
                        child: pw.Text(
                          pdfSafe(h),
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...propertyRows.map(
                (r) => pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text(pdfSafe(r.propertyName),
                          style: const pw.TextStyle(fontSize: 9)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text(
                        r.collectedInPeriod.toStringAsFixed(0),
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text(
                        r.totalOwedByTenants.toStringAsFixed(0),
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final canAccess = user != null &&
        (user.role == UserRole.landlord || user.role == UserRole.caretaker);

    if (!canAccess) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Reports'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          leading: buildBackLeading(context),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('You do not have access to reports.'),
          ),
        ),
      );
    }

    final isCaretaker = user!.role == UserRole.caretaker;
    final isLandlord = user.role == UserRole.landlord;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        actions: [
          if (!_loading && _error == null)
            IconButton(
              tooltip:
                  'Print or share PDF (choose paid up / defaulters / both)',
              icon: const Icon(Icons.print_outlined),
              onPressed: _printOrShare,
            ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _reload,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _reload,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSizes.paddingLarge),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isCaretaker &&
                            (_properties?.isEmpty ?? true))
                          Card(
                            color: AppColors.warning.withValues(alpha: 0.12),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSizes.paddingMedium),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline,
                                      color: AppColors.warning),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'No property assigned to your account. '
                                      'Once a landlord assigns you, reports will appear here.',
                                      style: AppTextStyles.bodyMedium,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (isLandlord &&
                            (_properties?.isEmpty ?? true))
                          Card(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSizes.paddingMedium),
                              child: Row(
                                children: [
                                  Icon(Icons.home_work_outlined,
                                      color: AppColors.primary),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Add at least one property to generate rent reports.',
                                      style: AppTextStyles.bodyMedium,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        _FiltersCard(
                          isCaretaker: isCaretaker,
                          isLandlord: isLandlord,
                          properties: _properties ?? [],
                          selectedPropertyId: _selectedPropertyId,
                          onPropertyChanged: isLandlord
                              ? (v) {
                                  setState(() => _selectedPropertyId = v);
                                  _reload();
                                }
                              : null,
                          granularity: _granularity,
                          onGranularityChanged: (g) =>
                              setState(() => _granularity = g),
                          day: _day,
                          onDayChanged: (d) => setState(() => _day = d),
                          month: _month,
                          year: _year,
                          onMonthChanged: (m) => setState(() => _month = m),
                          onYearChanged: (y) => setState(() => _year = y),
                        ),
                        const SizedBox(height: AppSizes.paddingLarge),
                        _SummaryCard(
                          collected: _collectedInPeriod,
                          totalOwed: _totalOwed,
                          paidUpCount: _paidUp.length,
                          defaultersCount: _defaulters.length,
                          rangeLabel:
                              ReportsService.formatRangeLabel(_range, _granularity),
                          scopeLabel: _scopeDescription(user),
                        ),
                        const SizedBox(height: AppSizes.paddingLarge),
                        _DataTableCard(
                          title: 'Paid up (zero outstanding balance)',
                          subtitle:
                              '${_paidUp.length} tenant(s)',
                          rows: _paidUp
                              .map(
                                (r) => _RowData(
                                  cells: [
                                    r.displayName,
                                    r.unitNumber,
                                    r.propertyName,
                                    r.outstanding.toStringAsFixed(0),
                                  ],
                                ),
                              )
                              .toList(),
                          columns: const [
                            'Tenant',
                            'Unit',
                            'Property',
                            'Outstanding (UGX)',
                          ],
                          emptyMessage: 'No tenants with zero balance in this scope.',
                        ),
                        const SizedBox(height: AppSizes.paddingLarge),
                        _DataTableCard(
                          title: 'Defaulters (amount owed)',
                          subtitle: '${_defaulters.length} tenant(s)',
                          rows: _defaulters
                              .map(
                                (r) => _RowData(
                                  cells: [
                                    r.displayName,
                                    r.unitNumber,
                                    r.propertyName,
                                    '${r.monthsOwed}',
                                    r.outstanding.toStringAsFixed(0),
                                  ],
                                ),
                              )
                              .toList(),
                          columns: const [
                            'Tenant',
                            'Unit',
                            'Property',
                            'Months owed',
                            'Amount owed (UGX)',
                          ],
                          emptyMessage: 'No defaulters — great job!',
                        ),
                        const SizedBox(height: AppSizes.paddingLarge),
                        _PropertyTableCard(rows: _propertyBreakdown),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
    );
  }
}

class _RowData {
  _RowData({required this.cells});
  final List<String> cells;
}

class _FiltersCard extends StatelessWidget {
  const _FiltersCard({
    required this.isCaretaker,
    required this.isLandlord,
    required this.properties,
    required this.selectedPropertyId,
    required this.onPropertyChanged,
    required this.granularity,
    required this.onGranularityChanged,
    required this.day,
    required this.onDayChanged,
    required this.month,
    required this.year,
    required this.onMonthChanged,
    required this.onYearChanged,
  });

  final bool isCaretaker;
  final bool isLandlord;
  final List<PropertyModel> properties;
  final String? selectedPropertyId;
  final void Function(String?)? onPropertyChanged;
  final ReportCollectionGranularity granularity;
  final ValueChanged<ReportCollectionGranularity> onGranularityChanged;
  final DateTime day;
  final ValueChanged<DateTime> onDayChanged;
  final int month;
  final int year;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onYearChanged;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final years = List.generate(
      DateTime.now().year - 2019 + 2,
      (i) => 2020 + i,
    );

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.paddingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.filter_list, color: AppColors.primary),
                const SizedBox(width: 8),
                Text('Filters', style: AppTextStyles.heading3),
              ],
            ),
            const SizedBox(height: AppSizes.paddingMedium),
            if (isCaretaker && properties.isNotEmpty)
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Property',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.borderRadius),
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                ),
                child: Text(
                  properties.first.name,
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            if (isLandlord && properties.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                value: selectedPropertyId,
                decoration: InputDecoration(
                  labelText: 'Property scope',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.borderRadius),
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All properties (combined)'),
                  ),
                  ...properties.map(
                    (p) => DropdownMenuItem<String?>(
                      value: p.id,
                      child: Text(p.name),
                    ),
                  ),
                ],
                onChanged: onPropertyChanged,
              ),
            ],
            if (isLandlord && properties.isEmpty)
              Text(
                'Add a property to see reports.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            const SizedBox(height: AppSizes.paddingMedium),
            DropdownButtonFormField<ReportCollectionGranularity>(
              value: granularity,
              decoration: InputDecoration(
                labelText: 'Collection period (totals)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSizes.borderRadius),
                ),
                filled: true,
                fillColor: AppColors.surface,
              ),
              items: const [
                DropdownMenuItem(
                  value: ReportCollectionGranularity.day,
                  child: Text('Daily total'),
                ),
                DropdownMenuItem(
                  value: ReportCollectionGranularity.month,
                  child: Text('Monthly total'),
                ),
                DropdownMenuItem(
                  value: ReportCollectionGranularity.year,
                  child: Text('Annual total'),
                ),
              ],
              onChanged: (v) {
                if (v != null) onGranularityChanged(v);
              },
            ),
            const SizedBox(height: AppSizes.paddingMedium),
            if (granularity == ReportCollectionGranularity.day)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Day'),
                subtitle: Text(DateFormat('EEE, d MMM yyyy').format(day)),
                trailing: IconButton.filledTonal(
                  icon: const Icon(Icons.calendar_today),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: day,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) onDayChanged(picked);
                  },
                ),
              ),
            if (granularity == ReportCollectionGranularity.month) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: month,
                      decoration: InputDecoration(
                        labelText: 'Month',
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(AppSizes.borderRadius),
                        ),
                        filled: true,
                        fillColor: AppColors.surface,
                      ),
                      items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text(_months[i]),
                        ),
                      ),
                      onChanged: (v) {
                        if (v != null) onMonthChanged(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: year,
                      decoration: InputDecoration(
                        labelText: 'Year',
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(AppSizes.borderRadius),
                        ),
                        filled: true,
                        fillColor: AppColors.surface,
                      ),
                      items: years
                          .map(
                            (y) => DropdownMenuItem(
                              value: y,
                              child: Text('$y'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) onYearChanged(v);
                      },
                    ),
                  ),
                ],
              ),
            ],
            if (granularity == ReportCollectionGranularity.year)
              DropdownButtonFormField<int>(
                value: year,
                decoration: InputDecoration(
                  labelText: 'Year',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.borderRadius),
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                ),
                items: years
                    .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) onYearChanged(v);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.collected,
    required this.totalOwed,
    required this.paidUpCount,
    required this.defaultersCount,
    required this.rangeLabel,
    required this.scopeLabel,
  });

  final double collected;
  final double totalOwed;
  final int paidUpCount;
  final int defaultersCount;
  final String rangeLabel;
  final String scopeLabel;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.paddingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Summary', style: AppTextStyles.heading3),
            const SizedBox(height: 4),
            Text(
              scopeLabel,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              'Collection window: $rangeLabel',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.paddingMedium),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _MetricTile(
                  label: 'Collected in period',
                  value: '${collected.toStringAsFixed(0)} UGX',
                  icon: Icons.savings_outlined,
                  color: AppColors.success,
                ),
                _MetricTile(
                  label: 'Total outstanding',
                  value: '${totalOwed.toStringAsFixed(0)} UGX',
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.warning,
                ),
                _MetricTile(
                  label: 'Paid up',
                  value: '$paidUpCount',
                  icon: Icons.verified_outlined,
                  color: AppColors.primary,
                ),
                _MetricTile(
                  label: 'Defaulters',
                  value: '$defaultersCount',
                  icon: Icons.warning_amber_outlined,
                  color: AppColors.error,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 140, maxWidth: 200),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _DataTableCard extends StatelessWidget {
  const _DataTableCard({
    required this.title,
    required this.subtitle,
    required this.columns,
    required this.rows,
    required this.emptyMessage,
  });

  final String title;
  final String subtitle;
  final List<String> columns;
  final List<_RowData> rows;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSizes.paddingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.heading3),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Text(
                emptyMessage,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(
                        AppColors.primary.withValues(alpha: 0.12),
                      ),
                      columns: [
                        for (final c in columns)
                          DataColumn(
                            label: Text(
                              c,
                              style: AppTextStyles.bodySmall.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                      rows: [
                        for (final r in rows)
                          DataRow(
                            cells: [
                              for (final cell in r.cells)
                                DataCell(Text(cell)),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _PropertyTableCard extends StatelessWidget {
  const _PropertyTableCard({required this.rows});

  final List<PropertyFinancialRow> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSizes.paddingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('By property', style: AppTextStyles.heading3),
                const SizedBox(height: 4),
                Text(
                  'Collected in the selected period vs total owed by tenants today.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Text(
                'No properties in scope.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(
                        AppColors.primary.withValues(alpha: 0.12),
                      ),
                      columns: const [
                        DataColumn(label: Text('Property')),
                        DataColumn(label: Text('Collected (period)')),
                        DataColumn(label: Text('Owed by tenants')),
                      ],
                      rows: [
                        for (final r in rows)
                          DataRow(
                            cells: [
                              DataCell(Text(r.propertyName)),
                              DataCell(Text(
                                '${r.collectedInPeriod.toStringAsFixed(0)} UGX',
                              )),
                              DataCell(Text(
                                '${r.totalOwedByTenants.toStringAsFixed(0)} UGX',
                              )),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
