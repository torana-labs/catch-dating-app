import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';

/// One round of the guest's own, as a step of their schedule: who with or
/// where, then the round and its time, and what else there is to know.
class CompanionScheduleStep extends CatchSectionStep {
  /// A game: the partner, and in doubles the court and the other side.
  CompanionScheduleStep.game(
    AppLocalizations l10n, {
    required Event event,
    required EventSuccessRotationSlot slot,
    required Map<String, PublicProfile> profilesByUid,
    required DateTime now,
  }) : super(
         title: companionGameTitle(l10n, slot, profilesByUid),
         subtitle: _lines(
           companionRoundTime(
             l10n,
             event,
             round: slot.label,
             startsAt: slot.startsAt,
             endsAt: slot.endsAt,
           ),
           companionGameOpponents(l10n, slot, profilesByUid),
         ),
         status: _status(slot.startsAt, slot.endsAt, now),
       );

  /// A round at a table or in an area, with the people there.
  CompanionScheduleStep.group(
    AppLocalizations l10n, {
    required Event event,
    required EventSuccessGroupRotationSlot slot,
    required Map<String, PublicProfile> profilesByUid,
    required DateTime now,
  }) : super(
         title: slot.unitLabel,
         subtitle: _lines(
           companionRoundTime(
             l10n,
             event,
             round: slot.label,
             startsAt: slot.startsAt,
             endsAt: slot.endsAt,
           ),
           [
             for (final uid in slot.peerUids) ?profilesByUid[uid]?.name,
           ].join(', '),
         ),
         status: _status(slot.startsAt, slot.endsAt, now),
       );

  /// A round the guest sits out.
  CompanionScheduleStep.bench(
    AppLocalizations l10n, {
    required Event event,
    required EventSuccessSitOutSlot slot,
    required DateTime now,
  }) : super(
         title: l10n.companionBenchTitle,
         subtitle: _lines(
           companionRoundTime(
             l10n,
             event,
             round: slot.label,
             startsAt: slot.startsAt,
             endsAt: slot.endsAt,
           ),
           l10n.companionBenchBody,
         ),
         status: _status(slot.startsAt, slot.endsAt, now),
       );

  static String _lines(String round, String? body) =>
      [round, if (body != null && body.isNotEmpty) body].join('\n');

  static CatchSectionStepStatus _status(
    DateTime startsAt,
    DateTime endsAt,
    DateTime now,
  ) => now.isBefore(startsAt)
      ? CatchSectionStepStatus.next
      : now.isBefore(endsAt)
      ? CatchSectionStepStatus.current
      : CatchSectionStepStatus.done;
}

/// A round and when it runs, in the event's own time, such as
/// "Round 1 · 7:00 to 7:20 PM".
String companionRoundTime(
  AppLocalizations l10n,
  Event event, {
  required String round,
  required DateTime startsAt,
  required DateTime endsAt,
}) => l10n.companionRoundTime(
  round: round,
  time: AppTimeFormatters.timeSpan(
    event.localTime(startsAt),
    event.localTime(endsAt),
  ),
);

String companionGameTitle(
  AppLocalizations l10n,
  EventSuccessRotationSlot slot,
  Map<String, PublicProfile> profilesByUid,
) {
  final partner =
      profilesByUid[slot.peerUid]?.name ??
      l10n.eventSuccessEventSuccessCompanionLiveCardsVisiblecopyPartner;
  return slot.isDoubles
      ? l10n.companionDoublesPartner(partner: partner)
      : partner;
}

/// The court and the other side of a doubles game. Null for any other round.
String? companionGameOpponents(
  AppLocalizations l10n,
  EventSuccessRotationSlot slot,
  Map<String, PublicProfile> profilesByUid,
) {
  if (slot.opponentUids.length != 2) return null;
  final [opponentA, opponentB] = [
    for (final uid in slot.opponentUids)
      profilesByUid[uid]?.name ?? l10n.eventSuccessCompanionDoublesOpponent,
  ];
  return l10n.companionDoublesOpponents(
    court: (slot.courtIndex ?? slot.unitIndex ?? 0) + 1,
    opponentA: opponentA,
    opponentB: opponentB,
  );
}
