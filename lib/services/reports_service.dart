import 'package:flutter/foundation.dart';

import '../models/payment_model.dart';
import '../models/property_model.dart';
import '../models/tenant_model.dart';

/// Day / month / year buckets for “collected in period” totals.
enum ReportCollectionGranularity { day, month, year }

@immutable
class ReportDateRange {
  const ReportDateRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) =>
      !t.isBefore(start) && !t.isAfter(end);
}

/// Which tenant tables to include when exporting the report PDF.
enum ReportTenantPdfSection {
  /// Paid up + defaulters tables (full).
  both,
  /// Only tenants with zero outstanding.
  paidUpOnly,
  /// Only tenants with amount owed (includes months owed column).
  defaultersOnly,
}

@immutable
class TenantBalanceRow {
  const TenantBalanceRow({
    required this.tenantId,
    required this.displayName,
    required this.unitNumber,
    required this.propertyId,
    required this.propertyName,
    required this.outstanding,
    required this.monthsOwed,
  });

  final String tenantId;
  final String displayName;
  final String unitNumber;
  final String propertyId;
  final String propertyName;
  final double outstanding;
  /// Estimated months behind / covered by pending rent (see [monthsOwedForTenant]).
  final int monthsOwed;
}

@immutable
class PropertyFinancialRow {
  const PropertyFinancialRow({
    required this.propertyId,
    required this.propertyName,
    required this.collectedInPeriod,
    required this.totalOwedByTenants,
  });

  final String propertyId;
  final String propertyName;
  final double collectedInPeriod;
  final double totalOwedByTenants;
}

/// Rent / arrears logic for reporting (aligned with tenant Payments screen).
class ReportsService {
  ReportsService._();

  static String tenantDisplayName(TenantModel t) {
    final raw = t.additionalInfo?['fullName'];
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    final u = t.unitNumber.trim();
    return u.isNotEmpty ? 'Unit $u' : 'Tenant ${t.id.substring(0, 6)}…';
  }

  /// Effective “money received” timestamp for a paid payment.
  static DateTime? paidTimestamp(PaymentModel p) {
    if (p.status != PaymentStatus.paid) return null;
    return p.paidDate ?? p.updatedAt ?? p.createdAt;
  }

  /// Outstanding rent for [tenant] using their payment history.
  static double outstandingForTenant(
    TenantModel tenant,
    List<PaymentModel> payments,
  ) {
    double pendingSum = 0;
    for (final p in payments) {
      if (p.status == PaymentStatus.pending ||
          p.status == PaymentStatus.overdue) {
        pendingSum += p.amount;
      }
    }
    if (pendingSum > 0) return pendingSum;

    DateTime? coverageEnd;
    for (final p in payments) {
      if (p.status == PaymentStatus.paid && p.periodEnd != null) {
        if (coverageEnd == null || p.periodEnd!.isAfter(coverageEnd)) {
          coverageEnd = p.periodEnd;
        }
      }
    }
    final now = DateTime.now();
    if (coverageEnd == null || coverageEnd.isBefore(now)) {
      return tenant.monthlyRent;
    }
    return 0;
  }

  /// Months owed: sum of months on pending/overdue payments, or derived from
  /// amounts vs monthly rent; if rent period has lapsed with no pending, 1 month.
  static int monthsOwedForTenant(
    TenantModel tenant,
    List<PaymentModel> payments,
  ) {
    int totalMonths = 0;
    var hasPending = false;
    final rent = tenant.monthlyRent;
    for (final p in payments) {
      if (p.status != PaymentStatus.pending &&
          p.status != PaymentStatus.overdue) {
        continue;
      }
      hasPending = true;
      if (p.months > 0) {
        totalMonths += p.months;
      } else if (rent > 0) {
        final m = (p.amount / rent).ceil();
        totalMonths += m < 1 ? 1 : m;
      }
    }
    if (hasPending) {
      if (totalMonths > 0) return totalMonths;
      double sum = 0;
      for (final p in payments) {
        if (p.status == PaymentStatus.pending ||
            p.status == PaymentStatus.overdue) {
          sum += p.amount;
        }
      }
      if (rent > 0 && sum > 0) {
        final m = (sum / rent).ceil();
        return m < 1 ? 1 : m;
      }
      return 0;
    }

    DateTime? coverageEnd;
    for (final p in payments) {
      if (p.status == PaymentStatus.paid && p.periodEnd != null) {
        if (coverageEnd == null || p.periodEnd!.isAfter(coverageEnd)) {
          coverageEnd = p.periodEnd;
        }
      }
    }
    final now = DateTime.now();
    if (coverageEnd == null || coverageEnd.isBefore(now)) {
      return 1;
    }
    return 0;
  }

  static ReportDateRange rangeForGranularity({
    required ReportCollectionGranularity granularity,
    required DateTime day,
    required int calendarMonth,
    required int calendarYear,
  }) {
    switch (granularity) {
      case ReportCollectionGranularity.day:
        final s = DateTime(day.year, day.month, day.day);
        final e = DateTime(day.year, day.month, day.day, 23, 59, 59, 999);
        return ReportDateRange(start: s, end: e);
      case ReportCollectionGranularity.month:
        final s = DateTime(calendarYear, calendarMonth, 1);
        final e = DateTime(calendarYear, calendarMonth + 1, 0, 23, 59, 59, 999);
        return ReportDateRange(start: s, end: e);
      case ReportCollectionGranularity.year:
        final s = DateTime(calendarYear, 1, 1);
        final e = DateTime(calendarYear, 12, 31, 23, 59, 59, 999);
        return ReportDateRange(start: s, end: e);
    }
  }

  static String formatRangeLabel(
    ReportDateRange range,
    ReportCollectionGranularity g,
  ) {
    switch (g) {
      case ReportCollectionGranularity.day:
        return '${range.start.day}/${range.start.month}/${range.start.year}';
      case ReportCollectionGranularity.month:
        return '${range.start.month}/${range.start.year}';
      case ReportCollectionGranularity.year:
        return '${range.start.year}';
    }
  }

  /// Sum of successful payments whose paid timestamp falls in [range].
  static double collectedInRange(
    List<PaymentModel> allPayments,
    ReportDateRange range,
  ) {
    double sum = 0;
    for (final p in allPayments) {
      if (p.status != PaymentStatus.paid) continue;
      final ts = paidTimestamp(p);
      if (ts == null) continue;
      if (range.contains(ts)) sum += p.amount;
    }
    return sum;
  }

  static List<TenantBalanceRow> buildTenantRows({
    required List<TenantModel> tenants,
    required List<PaymentModel> allPayments,
    required Map<String, String> propertyNameById,
  }) {
    final byTenant = <String, List<PaymentModel>>{};
    for (final p in allPayments) {
      byTenant.putIfAbsent(p.tenantId, () => []).add(p);
    }

    final rows = <TenantBalanceRow>[];
    for (final t in tenants) {
      final list = byTenant[t.id] ?? [];
      final o = outstandingForTenant(t, list);
      final m0 = monthsOwedForTenant(t, list);
      // Keep months consistent with outstanding (edge cases).
      final m = (o > 0.009 && m0 == 0) ? 1 : m0;
      rows.add(
        TenantBalanceRow(
          tenantId: t.id,
          displayName: tenantDisplayName(t),
          unitNumber: t.unitNumber,
          propertyId: t.propertyId,
          propertyName: propertyNameById[t.propertyId] ?? '—',
          outstanding: o,
          monthsOwed: m,
        ),
      );
    }
    rows.sort((a, b) {
      final byP = a.propertyName.compareTo(b.propertyName);
      if (byP != 0) return byP;
      return a.displayName.compareTo(b.displayName);
    });
    return rows;
  }

  static List<PropertyFinancialRow> perPropertyBreakdown({
    required List<PropertyModel> propertiesInScope,
    required List<TenantModel> tenantsInScope,
    required List<PaymentModel> allPaymentsInScope,
    required ReportDateRange range,
  }) {
    final nameById = {
      for (final p in propertiesInScope) p.id: p.name,
    };
    final tenantByProperty = <String, List<TenantModel>>{};
    for (final t in tenantsInScope) {
      tenantByProperty.putIfAbsent(t.propertyId, () => []).add(t);
    }
    final paymentsByTenant = <String, List<PaymentModel>>{};
    for (final p in allPaymentsInScope) {
      paymentsByTenant.putIfAbsent(p.tenantId, () => []).add(p);
    }

    final rows = <PropertyFinancialRow>[];
    for (final prop in propertiesInScope) {
      double owed = 0;
      final tList = tenantByProperty[prop.id] ?? [];
      for (final t in tList) {
        final pays = paymentsByTenant[t.id] ?? [];
        owed += outstandingForTenant(t, pays);
      }
      double collected = 0;
      for (final p in allPaymentsInScope) {
        if (p.propertyId != prop.id) continue;
        if (p.status != PaymentStatus.paid) continue;
        final ts = paidTimestamp(p);
        if (ts == null || !range.contains(ts)) continue;
        collected += p.amount;
      }
      rows.add(
        PropertyFinancialRow(
          propertyId: prop.id,
          propertyName: nameById[prop.id] ?? prop.name,
          collectedInPeriod: collected,
          totalOwedByTenants: owed,
        ),
      );
    }
    rows.sort((a, b) => a.propertyName.compareTo(b.propertyName));
    return rows;
  }
}
