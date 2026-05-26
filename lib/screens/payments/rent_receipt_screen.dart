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
import '../../services/tenant_service.dart';
import '../../utils/app_bar_leading.dart';
import '../../utils/constants.dart';
import '../../utils/pdf_text.dart';

/// Matches reference receipt styling (mint card, green chrome, row layout).
class _ReceiptPalette {
  static const Color appBarGreen = Color(0xFF2E7D32);
  static const Color headingGreen = Color(0xFF388E3C);
  static const Color darkGreenText = Color(0xFF1B5E20);
  static const Color cardMint = Color(0xFFE8F5E9);
  static const Color expiryMint = Color(0xFFC8E6C9);
  static const Color labelGray = Color(0xFF757575);
  static const Color valueBlack = Color(0xFF212121);
  static const Color pageBg = Color(0xFFF5F5F5);
}

/// Rent payment receipt (view, PDF, print/share). Route: `/payments/receipt/:paymentId`.
class RentReceiptScreen extends StatefulWidget {
  const RentReceiptScreen({super.key, required this.paymentId});

  final String paymentId;

  @override
  State<RentReceiptScreen> createState() => _RentReceiptScreenState();
}

class _RentReceiptScreenState extends State<RentReceiptScreen> {
  late Future<_ReceiptData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ReceiptData> _load() async {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) {
      return _ReceiptData.unauthorized('Please sign in to view this receipt.');
    }

    final paymentService = PaymentService();
    final payment = await paymentService.getPaymentById(widget.paymentId);
    if (payment == null) {
      return _ReceiptData.unauthorized('Payment not found.');
    }

    final propertyService = PropertyService();
    final tenantService = TenantService();
    final caretakerService = CaretakerService();

    final property =
        await propertyService.getPropertyById(payment.propertyId);
    final tenant = await tenantService.getTenantById(payment.tenantId);

    final allowed = await _canViewReceipt(
      user: user,
      payment: payment,
      property: property,
      tenantService: tenantService,
      caretakerService: caretakerService,
    );
    if (!allowed) {
      return _ReceiptData.unauthorized('You do not have access to this receipt.');
    }

    return _ReceiptData(
      ok: true,
      payment: payment,
      property: property,
      tenant: tenant,
    );
  }

  static Future<bool> _canViewReceipt({
    required UserModel user,
    required PaymentModel payment,
    required PropertyModel? property,
    required TenantService tenantService,
    required CaretakerService caretakerService,
  }) async {
    if (payment.landlordId != null && payment.landlordId == user.id) {
      return true;
    }
    if (property != null && property.landlordId == user.id) {
      return true;
    }

    if (user.role == UserRole.tenant) {
      final t = await tenantService.getTenantByUserId(user.id);
      return t != null && t.id == payment.tenantId;
    }

    if (user.role == UserRole.caretaker) {
      final c = await caretakerService.getCaretakerByUserId(user.id);
      return c != null && c.propertyId == payment.propertyId;
    }

    return false;
  }

  static String _shortDate(DateTime? d) {
    if (d == null) return '-';
    return DateFormat('dd/MM/yyyy').format(d);
  }

  static String _propertyAddress(PropertyModel? p) {
    if (p == null) return '-';
    final a = p.address.trim();
    if (a.isNotEmpty) return a;
    final loc = p.location.trim();
    if (loc.isNotEmpty) return loc;
    return '-';
  }

  Future<void> _printPdf(_ReceiptData data) async {
    final bytes = await _buildPdf(data);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> _sharePdf(_ReceiptData data) async {
    final payment = data.payment!;
    final bytes = await _buildPdf(data);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'mrms-receipt-${payment.id}.pdf',
    );
  }

  Future<Uint8List> _buildPdf(_ReceiptData data) async {
    final payment = data.payment!;
    final property = data.property;
    final tenant = data.tenant;
    final propertyName = property?.name ?? '-';
    final unit = tenant?.unitNumber.trim().isNotEmpty == true
        ? tenant!.unitNumber.trim()
        : '-';
    final tenantName =
        tenant?.additionalInfo?['fullName'] as String? ?? '-';
    final paid = payment.paidDate ?? payment.updatedAt ?? payment.createdAt;
    final address = _propertyAddress(property);
    final isPaid = payment.status == PaymentStatus.paid;
    final periodLine =
        '${_shortDate(payment.periodStart)} -> ${_shortDate(payment.periodEnd)}';

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.all(20),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFE8F5E9),
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  isPaid ? 'Rent receipt' : 'Payment details',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFF1B5E20),
                  ),
                ),
                pw.SizedBox(height: 16),
                pw.Text(
                  isPaid ? 'Payment received' : 'Payment record',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFF388E3C),
                  ),
                ),
                pw.Divider(color: PdfColors.grey300),
                _pdfKv('Receipt reference', payment.id),
                _pdfKv('Paid on', _shortDate(paid)),
                _pdfKv('Tenant', tenantName),
                _pdfKv('Unit', unit),
                _pdfKv('Property', propertyName),
                _pdfKv('Address', address),
                pw.Divider(color: PdfColors.grey300),
                _pdfKv(
                  'Amount paid',
                  '${payment.amount.toStringAsFixed(0)} ${payment.currency}',
                ),
                _pdfKv('Payment method', payment.method.displayName),
                _pdfKv('Months covered', '${payment.months}'),
                _pdfKv('Rental period', periodLine),
                if (payment.periodEnd != null) ...[
                  pw.SizedBox(height: 12),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFFC8E6C9),
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(
                        color: PdfColor.fromInt(0xFF388E3C),
                        width: 1,
                      ),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Text(
                          'New rent expiry date',
                          style: pw.TextStyle(
                            fontSize: 10,
                            color: PdfColor.fromInt(0xFF1B5E20),
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          _shortDate(payment.periodEnd),
                          style: pw.TextStyle(
                            fontSize: 16,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromInt(0xFF1B5E20),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (payment.transactionId != null &&
                    payment.transactionId!.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 16),
                  _pdfKv(
                    'Transaction reference',
                    payment.transactionId!.trim(),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
    return doc.save();
  }

  static pw.Widget _pdfKv(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              pdfSafe(label),
              style: pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Text(
              pdfSafe(value),
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 10,
                color: PdfColors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _loadingAppBar(BuildContext context) {
    return AppBar(
      title: const Text('Rent receipt'),
      backgroundColor: _ReceiptPalette.appBarGreen,
      foregroundColor: Colors.white,
      elevation: 0,
      leading: buildBackLeading(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ReceiptData>(
      future: _future,
      builder: (context, snap) {
        final loading =
            snap.connectionState == ConnectionState.waiting;

        if (loading) {
          return Scaffold(
            backgroundColor: _ReceiptPalette.pageBg,
            appBar: _loadingAppBar(context),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final data = snap.data;
        if (data == null || !data.ok) {
          return Scaffold(
            backgroundColor: _ReceiptPalette.pageBg,
            appBar: AppBar(
              title: const Text('Rent receipt'),
              backgroundColor: _ReceiptPalette.appBarGreen,
              foregroundColor: Colors.white,
              leading: buildBackLeading(context),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingLarge),
                child: Text(
                  data?.message ?? 'Could not load receipt.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        final payment = data.payment!;
        final tenant = data.tenant;
        final property = data.property;
        final paid = payment.paidDate ?? payment.updatedAt ?? payment.createdAt;
        final isPaid = payment.status == PaymentStatus.paid;
        final tenantName =
            tenant?.additionalInfo?['fullName'] as String? ?? '—';
        final unit = tenant?.unitNumber.trim().isNotEmpty == true
            ? tenant!.unitNumber.trim()
            : '—';
        final propertyName = property?.name ?? '—';
        final address = _propertyAddress(property);
        final periodLine =
            '${_shortDate(payment.periodStart)} → ${_shortDate(payment.periodEnd)}';
        final tx = payment.transactionId?.trim();

        return Scaffold(
          backgroundColor: _ReceiptPalette.pageBg,
          appBar: AppBar(
            title: const Text('Rent receipt'),
            backgroundColor: _ReceiptPalette.appBarGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            leading: buildBackLeading(context),
            actions: [
              IconButton(
                tooltip: 'Print',
                icon: const Icon(Icons.print_outlined),
                onPressed: () => _printPdf(data),
              ),
              IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => _sharePdf(data),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              decoration: BoxDecoration(
                color: _ReceiptPalette.cardMint,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _ReceiptPalette.headingGreen,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          Icons.receipt_long_outlined,
                          color: _ReceiptPalette.headingGreen,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isPaid ? 'Payment received' : 'Payment record',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: _ReceiptPalette.headingGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _receiptScreenDivider(),
                  _kvRow('Receipt reference', payment.id),
                  _kvRow('Paid on', _shortDate(paid)),
                  _kvRow('Tenant', tenantName),
                  _kvRow('Unit', unit),
                  _kvRow('Property', propertyName),
                  _kvRow('Address', address),
                  _receiptScreenDivider(),
                  _kvRow(
                    'Amount paid',
                    '${payment.amount.toStringAsFixed(0)} ${payment.currency}',
                  ),
                  _kvRow('Payment method', payment.method.displayName),
                  _kvRow('Months covered', '${payment.months}'),
                  _kvRow('Rental period', periodLine),
                  if (payment.periodEnd != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 14,
                      ),
                      decoration: BoxDecoration(
                        color: _ReceiptPalette.expiryMint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _ReceiptPalette.headingGreen,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'New rent expiry date',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _ReceiptPalette.darkGreenText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _shortDate(payment.periodEnd),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: _ReceiptPalette.darkGreenText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (tx != null && tx.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _kvRow('Transaction reference', tx),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Screen-only; print/PDF layout is unchanged.
  Widget _receiptScreenDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        height: 1.5,
        decoration: BoxDecoration(
          color: Colors.grey.shade600,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                height: 1.35,
                color: _ReceiptPalette.labelGray,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                height: 1.35,
                color: _ReceiptPalette.valueBlack,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptData {
  _ReceiptData({
    required this.ok,
    this.message,
    this.payment,
    this.property,
    this.tenant,
  });

  factory _ReceiptData.unauthorized(String message) {
    return _ReceiptData(ok: false, message: message);
  }

  final bool ok;
  final String? message;
  final PaymentModel? payment;
  final PropertyModel? property;
  final TenantModel? tenant;
}
