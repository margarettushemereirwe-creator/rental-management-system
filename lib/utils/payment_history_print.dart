import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/payment_model.dart';
import '../services/property_service.dart';
import '../services/tenant_service.dart';
import 'pdf_text.dart';
import 'payment_history_filter.dart';

String _fmtActivity(PaymentModel p) {
  final t = activityTimestampForHistoryPeriod(p);
  return DateFormat('dd/MM/yyyy HH:mm').format(t);
}

String _fmtPeriodEnd(PaymentModel p) {
  final e = p.periodEnd;
  if (e == null) return '-';
  return DateFormat('dd/MM/yyyy').format(e);
}

/// PDF table matching the on-screen payment list (filtered rows only).
Future<void> printPaymentHistoryPdf({
  required List<PaymentModel> payments,
  required String title,
  required String filterSummary,
  /// When non-null, overrides the property column for that property id (caretaker view).
  String? propertyNameForSingleProperty,
  String? singlePropertyId,
}) async {
  if (payments.isEmpty) return;

  final propertyService = PropertyService();
  final tenantService = TenantService();
  final propertyNames = <String, String>{};
  final tenantNames = <String, String>{};

  for (final p in payments) {
    if (!propertyNames.containsKey(p.propertyId)) {
      if (propertyNameForSingleProperty != null &&
          singlePropertyId != null &&
          p.propertyId == singlePropertyId) {
        propertyNames[p.propertyId] = propertyNameForSingleProperty;
      } else {
        final prop = await propertyService.getPropertyById(p.propertyId);
        propertyNames[p.propertyId] = prop?.name ?? p.propertyId;
      }
    }
    if (!tenantNames.containsKey(p.tenantId)) {
      final t = await tenantService.getTenantById(p.tenantId);
      if (t == null) {
      tenantNames[p.tenantId] = p.tenantId.length > 8
            ? '${p.tenantId.substring(0, 8)}...'
            : p.tenantId;
      } else {
        final fn = (t.additionalInfo?['fullName'] as String?)?.trim();
        tenantNames[p.tenantId] = (fn != null && fn.isNotEmpty)
            ? fn
            : (t.tenantEmail ?? 'Tenant');
      }
    }
  }

  final headers = [
    'Activity',
    'Amount',
    'Curr.',
    'Status',
    'Method',
    'Property',
    'Tenant',
    'Rent until',
  ];

  final rows = payments.map((p) {
    return [
      pdfSafe(_fmtActivity(p)),
      p.amount.toStringAsFixed(0),
      pdfSafe(p.currency),
      pdfSafe(p.status.toString()),
      pdfSafe(p.method.displayName),
      pdfSafe(propertyNames[p.propertyId] ?? p.propertyId),
      pdfSafe(tenantNames[p.tenantId] ?? p.tenantId),
      pdfSafe(_fmtPeriodEnd(p)),
    ];
  }).toList();

  final pdf = pw.Document();
  final generated = DateFormat.yMMMd().add_jm().format(DateTime.now());

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Text(
          pdfSafe(title),
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(pdfSafe(filterSummary), style: const pw.TextStyle(fontSize: 9)),
        pw.Text(pdfSafe('Generated: $generated'), style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: {
            0: const pw.FlexColumnWidth(1.5),
            1: const pw.FlexColumnWidth(0.85),
            2: const pw.FlexColumnWidth(0.55),
            3: const pw.FlexColumnWidth(0.85),
            4: const pw.FlexColumnWidth(0.9),
            5: const pw.FlexColumnWidth(1.15),
            6: const pw.FlexColumnWidth(1.1),
            7: const pw.FlexColumnWidth(0.85),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey300),
              children: headers
                  .map(
                    (h) => pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        pdfSafe(h),
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 7,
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
                        padding: const pw.EdgeInsets.all(3),
                        child: pw.Text(
                          pdfSafe(c),
                          style: const pw.TextStyle(fontSize: 6),
                        ),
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
