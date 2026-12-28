import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:flutter/foundation.dart';

/// The organizer's Outmore plan, free trial and bills as plain values, for
/// its owner only.
@immutable
class OrganizerBillState {
  const OrganizerBillState({
    required this.currencyCode,
    required this.now,
    this.bills,
    this.error,
    this.trial,
    this.plan = HostPlanStatus.ticketing,
  });

  final String currencyCode;

  /// The clock that decides whether a sent bill is overdue.
  final DateTime now;

  /// Newest first; null while they are first read.
  final List<HostOrganizerBill>? bills;

  /// The bills could not be read.
  final Object? error;

  /// The free trial, computed by the server; null while read or unreadable.
  final HostTrialStatus? trial;

  /// Ticketing or tools-only, as status; ticketing until read.
  final HostPlanStatus plan;
}
