import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_customer_revenue.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:flutter/foundation.dart';

/// Where a person's page is: still reading, showing them, or unable to read
/// the record.
enum HostPersonStatus { loading, ready, error }

/// One person as the People pages show them: their facts, what they spent,
/// their nights with the organizer, the team's tags and latest note, and the
/// calls it logged.
@immutable
class HostPersonState {
  const HostPersonState({
    required this.status,
    this.detail,
    this.error,
    this.marketCurrency = defaultCurrencyCode,
    this.calls = const <HostCustomerOutreach>[],
    this.callsFailed = false,
  });

  const HostPersonState.loading() : this(status: HostPersonStatus.loading);

  final HostPersonStatus status;
  final HostAudienceContactDetail? detail;
  final Object? error;

  /// The currency of the organizer's market, which [spent] is read in. The
  /// market catalog's default stands in until the organizer is known.
  final String marketCurrency;

  /// The newest calls the team logged with them, latest first.
  final List<HostCustomerOutreach> calls;

  /// The calls could not be read; the rest of the page stands.
  final bool callsFailed;

  String get name => detail?.displayName ?? '';

  /// Nights they came, from the attendance projection.
  int get nights => detail?.traits.attendedEventCount ?? 0;

  /// Nights they booked and did not come to.
  int get missed => detail?.traits.noShowCount ?? 0;

  /// Their first night with the organizer, when one is on record.
  DateTime? get since {
    DateTime? first;
    for (final event in detail?.events ?? const <HostAudienceEventFact>[]) {
      final start = event.eventStartAt;
      if (start == null) continue;
      if (first == null || start.isBefore(first)) first = start;
    }
    return first;
  }

  /// What they spent on tickets in the organizer's market currency
  /// ([marketCurrency]), or null when the revenue read has no total in it.
  /// Totals in other currencies are not added in.
  ({String currency, int amountMinor})? get spent {
    final amounts = detail?.revenue.amounts ?? const [];
    for (final amount in amounts) {
      if (amount.currency == marketCurrency) {
        return (currency: marketCurrency, amountMinor: amount.amountMinor);
      }
    }
    return null;
  }

  /// Records merged into this person that can still be undone, newest
  /// first.
  List<HostActiveContactMerge> get merges =>
      detail?.activeMerges ?? const <HostActiveContactMerge>[];

  /// Their nights, newest first.
  List<HostAudienceEventFact> get nightsWithYou {
    final events = [...?detail?.events];
    events.sort((a, b) {
      final left = a.eventStartAt;
      final right = b.eventStartAt;
      if (left == null || right == null) {
        return left == null ? (right == null ? 0 : 1) : -1;
      }
      return right.compareTo(left);
    });
    return events;
  }
}
