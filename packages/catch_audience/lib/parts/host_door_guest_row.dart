import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/parts/host_roster_labels.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Where a guest is at the door: still to come, in, on the waitlist, or
/// asking to join.
enum HostDoorGuestStatus { arriving, checkedIn, waitlist, asked }

/// One guest at the door as plain facts, composed from the attendee
/// listener, the participation listener, the roster labels and the local
/// attendance outbox.
@immutable
class HostDoorGuest {
  const HostDoorGuest({
    required this.attendeeId,
    required this.name,
    required this.status,
    this.userId,
    this.firstTime = false,
    this.priorNights,
    this.insight,
    this.paidMinor,
    this.paidCurrency,
    this.partySize = 1,
    this.checkedInAt,
    this.askedAt,
    this.waitlistPosition,
    this.offered = false,
    this.syncing = false,
    this.busy = false,
    this.keptUnder,
  });

  /// The attendee row the check-in writes to.
  final String attendeeId;

  /// The Catch account behind the row; let in and offer need it.
  final String? userId;
  final String name;
  final HostDoorGuestStatus status;

  /// The roster labels call this guest a first-timer with the organizer.
  final bool firstTime;

  /// Earlier nights with the organizer, from the roster labels.
  final int? priorNights;

  /// The guest's labels; null for staff, who may not read them.
  final HostEventRosterInsight? insight;

  /// The labels the door shows for this guest.
  List<HostRosterInsightSignal> get labels =>
      hostRosterRowLabels(insight, from: hostDoorLabels);

  /// What the guest paid, in minor units of [paidCurrency].
  final int? paidMinor;
  final String? paidCurrency;

  /// Places the guest's row holds: the guest and anyone on the same booking.
  final int partySize;
  final DateTime? checkedInAt;

  /// When the join request was made.
  final DateTime? askedAt;

  /// One-based place on the waitlist.
  final int? waitlistPosition;

  /// A waitlist place has been offered and is waiting on the guest.
  final bool offered;

  /// A check-in or undo is on this phone and not on the server yet; the row
  /// already shows where it is going.
  final bool syncing;

  /// A command for this guest is in flight.
  final bool busy;

  /// The list this guest was in when this phone checked them in or let them
  /// in. Their row keeps its place there until the host leaves that list, so
  /// nothing moves under a finger.
  final HostDoorGuestStatus? keptUnder;

  /// The list the guest's row is in.
  HostDoorGuestStatus get listedUnder => keptUnder ?? status;

  /// Whether the row's one action can run now.
  bool get canAct =>
      !busy &&
      !syncing &&
      switch (status) {
        HostDoorGuestStatus.arriving || HostDoorGuestStatus.checkedIn => true,
        HostDoorGuestStatus.asked => userId != null,
        HostDoorGuestStatus.waitlist => userId != null && !offered,
      };

  /// Matches a search over the name, ignoring case.
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    return needle.isEmpty || name.toLowerCase().contains(needle);
  }
}

/// A door guest as a system row: the avatar, the name with
/// "New" for a first-timer or their first label, the line for the guest's
/// status and the one action that status takes. Someone who is in, or whose
/// row only keeps its place, has no action: their row opens the guest.
class HostDoorGuestRow extends StatelessWidget {
  const HostDoorGuestRow({
    super.key,
    required this.guest,
    required this.onAction,
    this.onTap,
    this.format,
  });

  final HostDoorGuest guest;

  /// The status action; null draws the row without one, for staff who may
  /// not take it.
  final VoidCallback? onAction;

  /// Opens the guest: a payment, or who is in with Undo. Null leaves the row
  /// still.
  final VoidCallback? onTap;

  /// The event's format, for the "New" badge.
  final CatchFormat? format;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = guest.status;
    final meta = hostDoorGuestMeta(context, guest);
    final kept = guest.keptUnder != null && guest.keptUnder != status;
    return CatchIndexRow(
      title: guest.name,
      subtitle: meta.isEmpty ? null : meta,
      onTap: onTap,
      density: CatchIndexRowSize.compact,
      leading: CatchAvatar(
        size: GeneratedCatchSizeTokens.avatarLg,
        name: guest.name,
      ),
      badge: guest.firstTime
          ? CatchIndexRowBadge(label: l10n.doorGuestNew, format: format)
          : switch (guest.labels.firstOrNull) {
              final label? => hostRosterLabelBadge(l10n, label),
              null => null,
            },
      end: kept
          // Where they are now; who is in says when on their own line.
          ? CatchRowEnd.value(switch (status) {
              HostDoorGuestStatus.checkedIn => null,
              HostDoorGuestStatus.arriving => l10n.doorFilterArriving,
              // Let in, with their place still to pay for.
              HostDoorGuestStatus.waitlist => l10n.doorFilterWaitlist,
              HostDoorGuestStatus.asked => l10n.doorFilterAsked,
            })
          : onAction == null || status == HostDoorGuestStatus.checkedIn
          ? onTap == null
                ? const CatchRowEnd.none()
                : const CatchRowEnd.opens()
          : CatchRowEnd.action(
              label: switch (status) {
                HostDoorGuestStatus.arriving ||
                HostDoorGuestStatus.checkedIn => l10n.doorGuestCheckIn,
                HostDoorGuestStatus.asked => l10n.doorGuestLetIn,
                HostDoorGuestStatus.waitlist => l10n.doorGuestOffer,
              },
              onPressed: guest.canAct ? onAction : null,
            ),
    );
  }
}

/// The line under a door guest's name: when they came in, when they asked,
/// their place on the waitlist, or what they paid and how often they have
/// come before.
String hostDoorGuestMeta(BuildContext context, HostDoorGuest guest) {
  final l10n = context.l10n;
  final localizations = MaterialLocalizations.of(context);
  String time(DateTime at) =>
      localizations.formatTimeOfDay(TimeOfDay.fromDateTime(at.toLocal()));
  final history = hostNightsBefore(l10n, guest.priorNights);
  final labels = [
    for (final label in guest.labels.skip(guest.firstTime ? 0 : 1))
      hostRosterLabelText(l10n, label),
  ];
  final paid = switch (guest.paidMinor) {
    final amount? when amount > 0 => l10n.doorGuestPaid(
      amount: formatMinorCurrency(
        amount,
        currencyCode: guest.paidCurrency ?? defaultCurrencyCode,
      ),
    ),
    _ => null,
  };
  final places = guest.partySize > 1
      ? l10n.doorGuestPlaces(count: guest.partySize)
      : null;
  final parts = <String>[
    ...switch (guest.status) {
      HostDoorGuestStatus.arriving => [?places, ?paid, ?history, ...labels],
      HostDoorGuestStatus.checkedIn => [
        ?places,
        switch (guest.checkedInAt) {
          final at? when !guest.syncing => l10n.doorGuestInAt(time: time(at)),
          _ => l10n.doorGuestInJustNow,
        },
      ],
      HostDoorGuestStatus.asked => [
        if (guest.askedAt case final at?) l10n.doorGuestAskedAt(time: time(at)),
        ?history,
        ...labels,
      ],
      HostDoorGuestStatus.waitlist => [
        if (guest.offered)
          l10n.doorGuestOffered
        else if (guest.waitlistPosition case final position?)
          position == 1
              ? l10n.doorGuestFirstOnWaitlist
              : l10n.doorGuestWaitlistPosition(position: position),
      ],
    },
    if (guest.syncing) l10n.doorGuestNotSynced,
  ];
  return parts.join(' · ');
}
