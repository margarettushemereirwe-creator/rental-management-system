import 'package:flutter/material.dart';

import '../models/payment_model.dart';

/// How to narrow successful rent payments on the landlord/caretaker Payments screen.
enum PaymentHistoryPeriod {
  all,
  daily,
  weekly,
  monthly,
  annual,
  /// Activity on a calendar day chosen by the user (not necessarily today).
  specificDate,
}

extension PaymentHistoryPeriodX on PaymentHistoryPeriod {
  String get label {
    switch (this) {
      case PaymentHistoryPeriod.all:
        return 'All';
      case PaymentHistoryPeriod.daily:
        return 'Today';
      case PaymentHistoryPeriod.weekly:
        return 'This week';
      case PaymentHistoryPeriod.monthly:
        return 'This month';
      case PaymentHistoryPeriod.annual:
        return 'This year';
      case PaymentHistoryPeriod.specificDate:
        return 'Pick date';
    }
  }

  String get hint {
    switch (this) {
      case PaymentHistoryPeriod.all:
        return 'All records, most recent activity first';
      case PaymentHistoryPeriod.daily:
        return 'Activity today (paid date or last update)';
      case PaymentHistoryPeriod.weekly:
        return 'Activity this calendar week (Mon–Sun)';
      case PaymentHistoryPeriod.monthly:
        return 'Activity this calendar month';
      case PaymentHistoryPeriod.annual:
        return 'Activity this calendar year';
      case PaymentHistoryPeriod.specificDate:
        return 'Activity on the selected calendar day';
    }
  }

  IconData get icon {
    switch (this) {
      case PaymentHistoryPeriod.all:
        return Icons.payments_outlined;
      case PaymentHistoryPeriod.daily:
        return Icons.today_outlined;
      case PaymentHistoryPeriod.weekly:
        return Icons.date_range_outlined;
      case PaymentHistoryPeriod.monthly:
        return Icons.calendar_month_outlined;
      case PaymentHistoryPeriod.annual:
        return Icons.calendar_today_outlined;
      case PaymentHistoryPeriod.specificDate:
        return Icons.event_available_outlined;
    }
  }
}

/// Date used for period filters: paid uses [PaymentModel.paidDate] when set;
/// failed/cancelled/pending use last activity ([updatedAt] / [createdAt]).
DateTime activityTimestampForHistoryPeriod(PaymentModel p) {
  if (p.status == PaymentStatus.paid) {
    return p.paidDate ?? p.updatedAt ?? p.createdAt;
  }
  return p.updatedAt ?? p.createdAt;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool _sameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Monday 00:00 of the week containing [d] (weekday: Mon=1 … Sun=7).
DateTime _startOfWeekContaining(DateTime d) {
  final day = _dateOnly(d);
  return day.subtract(Duration(days: day.weekday - 1));
}

DateTime _endOfWeekContaining(DateTime d) {
  final start = _startOfWeekContaining(d);
  return DateTime(
    start.year,
    start.month,
    start.day,
    23,
    59,
    59,
    999,
  ).add(const Duration(days: 6));
}

bool _inCurrentCalendarWeek(DateTime t, DateTime now) {
  final start = _startOfWeekContaining(now);
  final end = _endOfWeekContaining(now);
  return !t.isBefore(start) && !t.isAfter(end);
}

bool _paymentMatchesPeriod(
  PaymentModel p,
  PaymentHistoryPeriod period, {
  DateTime? specificCalendarDate,
}) {
  final t = activityTimestampForHistoryPeriod(p);
  final now = DateTime.now();
  switch (period) {
    case PaymentHistoryPeriod.all:
      return true;
    case PaymentHistoryPeriod.daily:
      return _sameCalendarDay(t, now);
    case PaymentHistoryPeriod.weekly:
      return _inCurrentCalendarWeek(t, now);
    case PaymentHistoryPeriod.monthly:
      return t.year == now.year && t.month == now.month;
    case PaymentHistoryPeriod.annual:
      return t.year == now.year;
    case PaymentHistoryPeriod.specificDate:
      final d = specificCalendarDate;
      if (d == null) return false;
      return _sameCalendarDay(t, d);
  }
}

/// Filters [payments] to those whose activity falls in [period].
/// For [PaymentHistoryPeriod.specificDate], pass [specificCalendarDate] (date-only).
List<PaymentModel> filterPaymentsByHistoryPeriod(
  List<PaymentModel> payments,
  PaymentHistoryPeriod period, {
  DateTime? specificCalendarDate,
}) {
  DateTime? day;
  if (period == PaymentHistoryPeriod.specificDate &&
      specificCalendarDate != null) {
    day = _dateOnly(specificCalendarDate);
  }
  return payments
      .where((p) => _paymentMatchesPeriod(
            p,
            period,
            specificCalendarDate: day,
          ))
      .toList();
}

/// Narrow landlord/caretaker history to successful, failed/cancelled, or all.
enum PaymentOutcomeFilter {
  all,
  successful,
  failed,
}

extension PaymentOutcomeFilterX on PaymentOutcomeFilter {
  String get label {
    switch (this) {
      case PaymentOutcomeFilter.all:
        return 'All';
      case PaymentOutcomeFilter.successful:
        return 'Successful';
      case PaymentOutcomeFilter.failed:
        return 'Failed';
    }
  }

  String get hint {
    switch (this) {
      case PaymentOutcomeFilter.all:
        return 'Paid, pending, failed, and cancelled';
      case PaymentOutcomeFilter.successful:
        return 'Completed (paid) rent only';
      case PaymentOutcomeFilter.failed:
        return 'Failed or cancelled attempts';
    }
  }

  IconData get icon {
    switch (this) {
      case PaymentOutcomeFilter.all:
        return Icons.list_alt_outlined;
      case PaymentOutcomeFilter.successful:
        return Icons.check_circle_outline;
      case PaymentOutcomeFilter.failed:
        return Icons.error_outline;
    }
  }
}

bool _isFailedOrCancelled(PaymentModel p) =>
    p.status == PaymentStatus.failed || p.status == PaymentStatus.cancelled;

/// Filters by [PaymentOutcomeFilter] (applied before period filter).
List<PaymentModel> filterPaymentsByOutcome(
  List<PaymentModel> payments,
  PaymentOutcomeFilter outcome,
) {
  switch (outcome) {
    case PaymentOutcomeFilter.all:
      return List<PaymentModel>.from(payments);
    case PaymentOutcomeFilter.successful:
      return payments.where((p) => p.status == PaymentStatus.paid).toList();
    case PaymentOutcomeFilter.failed:
      return payments.where(_isFailedOrCancelled).toList();
  }
}
