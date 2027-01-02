import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_customer_revenue.dart';
import 'package:catch_audience/domain/crm/host_customer_timeline.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:flutter/foundation.dart';

/// Where a person's page is: still reading, showing them, or unable to read
/// the record.
enum HostPersonStatus { loading, ready, error }

/// Where a person's history is: still reading, read, or unable to read.
enum HostPersonHistoryStatus { loading, ready, error }

/// What the server keeps about a person beyond the page's own listeners:
/// where they came from, what they answered about WhatsApp, and the messages
/// between them and the team. It arrives after the page.
@immutable
class HostPersonHistory {
  const HostPersonHistory({
    required this.status,
    this.origins = const <HostCustomerOrigin>[],
    this.permission,
    this.messages = const <HostCustomerTimelineEntry>[],
    this.messagesPartial = false,
  });

  const HostPersonHistory.loading()
    : this(status: HostPersonHistoryStatus.loading);

  /// The history of a whole contact record. Messages are the typed ones and
  /// the sends that left the team, newest first; a message by hand that
  /// nobody opened was never a message.
  factory HostPersonHistory.fromRecord(HostAudienceContactDetail record) {
    final messages = [
      for (final entry in record.timeline)
        if (entry is HostCustomerReplyTimelineEntry ||
            (entry is HostCustomerSendTimelineEntry &&
                entry.observation != HostCustomerTimelineObservation.notSent))
          entry,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    const unavailable = HostCustomerTimelineCoverageValue.unavailable;
    return HostPersonHistory(
      status: HostPersonHistoryStatus.ready,
      origins: record.origins,
      permission: record.whatsappPermission,
      messages: List.unmodifiable(messages),
      messagesPartial:
          record.timelineCoverage.sends !=
              HostCustomerTimelineCoverageValue.exact ||
          record.timelineCoverage.replies == unavailable,
    );
  }

  final HostPersonHistoryStatus status;
  final List<HostCustomerOrigin> origins;

  /// Null until the record is read; the page's own row has the plain answer.
  final HostCustomerWhatsappPermission? permission;
  final List<HostCustomerTimelineEntry> messages;

  /// Part of the messages could not be read, or there are more on record.
  final bool messagesPartial;
}

/// One person as the People pages show them: their facts, what they spent,
/// their nights with the organizer, the team's tags and notes, the calls it
/// logged, and their [history].
@immutable
class HostPersonState {
  const HostPersonState({
    required this.status,
    this.detail,
    this.error,
    this.marketCurrency = defaultCurrencyCode,
    this.calls = const <HostCustomerOutreach>[],
    this.callsFailed = false,
    this.history = const HostPersonHistory.loading(),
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

  /// Where they came from, their WhatsApp answers and their messages.
  final HostPersonHistory history;

  /// What they answered about WhatsApp: the record with its dates and form
  /// once read, else the plain answer on their directory row.
  HostCustomerWhatsappPermission? get whatsappPermission =>
      history.permission ?? detail?.whatsappPermission;

  String get name => detail?.displayName ?? '';

  /// Nights they came, from the attendance projection.
  int get nights => detail?.traits.attendedEventCount ?? 0;

  /// Nights they booked and did not come to.
  int get missed => detail?.traits.noShowCount ?? 0;

  /// The first night they came to, when one is on record. A booking, an
  /// invitation or a night they missed is not one.
  DateTime? get since {
    DateTime? first;
    for (final event in detail?.events ?? const <HostAudienceEventFact>[]) {
      final start = event.eventStartAt;
      if (start == null || !event.checkedIn) continue;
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

/// What the host started on a person's page that is still on its way, and why
/// the last try of it did not go through.
@immutable
class HostPersonAttempts {
  const HostPersonAttempts({
    this.messaging = false,
    this.messageError,
    this.removing = false,
    this.removeError,
    this.undoing = const {},
    this.undoErrors = const {},
  });

  /// A conversation is being opened.
  final bool messaging;
  final Object? messageError;

  /// The person is being removed; nothing else in the menu can start.
  final bool removing;
  final Object? removeError;

  /// The receipts of the merges being undone.
  final Set<String> undoing;

  /// Why a merge was not undone, by its receipt.
  final Map<String, Object> undoErrors;
}
