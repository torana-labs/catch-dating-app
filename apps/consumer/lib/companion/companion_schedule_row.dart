import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One round of a guest's schedule: when, then who or where in bold, then
/// what else helps them find it.
class CompanionScheduleRow extends StatelessWidget {
  /// A game: the partner, and in doubles the court and the other side.
  CompanionScheduleRow.game({
    super.key,
    required this.event,
    required EventSuccessRotationSlot slot,
    required Map<String, PublicProfile> profilesByUid,
    required AppLocalizations l10n,
  }) : round = slot.label,
       startsAt = slot.startsAt,
       endsAt = slot.endsAt,
       title = companionGameTitle(l10n, slot, profilesByUid),
       body = companionGameOpponents(l10n, slot, profilesByUid);

  /// A round at a table or in an area, with the people there.
  CompanionScheduleRow.group({
    super.key,
    required this.event,
    required EventSuccessGroupRotationSlot slot,
    required Map<String, PublicProfile> profilesByUid,
  }) : round = slot.label,
       startsAt = slot.startsAt,
       endsAt = slot.endsAt,
       title = slot.unitLabel,
       body = slot.peerUids
           .map((uid) => profilesByUid[uid]?.name)
           .nonNulls
           .join(', ');

  /// A round the guest sits out.
  CompanionScheduleRow.bench({
    super.key,
    required this.event,
    required EventSuccessSitOutSlot slot,
    required AppLocalizations l10n,
  }) : round = slot.label,
       startsAt = slot.startsAt,
       endsAt = slot.endsAt,
       title = l10n.companionBenchTitle,
       body = l10n.companionBenchBody;

  final Event event;
  final String round;
  final DateTime startsAt;
  final DateTime endsAt;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final body = this.body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CatchText(
          companionRoundTime(
            context.l10n,
            event,
            round: round,
            startsAt: startsAt,
            endsAt: endsAt,
          ),
          variant: CatchTextVariant.bodySmall,
          numeric: true,
        ),
        CatchText(title, variant: CatchTextVariant.titleBar),
        if (body != null && body.isNotEmpty) CatchText(body),
      ],
    );
  }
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
