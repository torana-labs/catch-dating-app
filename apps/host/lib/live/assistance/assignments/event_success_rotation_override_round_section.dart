import 'dart:async';

import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_draft.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One round's pairs, guest by guest: who each is with. Tapping a guest gives
/// them another partner.
class EventSuccessRotationOverrideRoundSection extends StatelessWidget {
  const EventSuccessRotationOverrideRoundSection({
    super.key,
    required this.round,
    required this.guests,
    required this.onChanged,
    this.titled = false,
  });

  /// Changed in place; [onChanged] says that it was.
  final RotationOverrideRoundDraft round;
  final List<EventSuccessAssignmentGuest> guests;
  final VoidCallback onChanged;

  /// Says which round it is, where there are several.
  final bool titled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: titled
          ? l10n.eventSuccessEventSuccessHostOverridesTextRoundValue1(
              value1: round.roundIndex + 1,
            )
          : null,
      children: [
        for (final guest in guests)
          CatchPersonRow(
            key: ValueKey('overrides.pair.${round.roundIndex}.${guest.uid}'),
            name: guest.name,
            imageUrl: guest.photoUrl,
            support: _with(l10n, guest.uid),
            onTap: () => unawaited(_choose(context, guest)),
          ),
      ],
    );
  }

  String _name(AppLocalizations l10n, EventSuccessAssignmentGuest guest) =>
      guest.name ?? l10n.eventSuccessEventSuccessHostSharedVisiblecopyAttendee;

  String _with(AppLocalizations l10n, String uid) {
    final partner = round.partnerOf(uid);
    if (partner == null) return l10n.eventSuccessOverridesNobody;
    return l10n.eventSuccessOverridesWith(
      name: _name(l10n, guests.firstWhere((guest) => guest.uid == partner)),
    );
  }

  Future<void> _choose(
    BuildContext context,
    EventSuccessAssignmentGuest guest,
  ) async {
    final l10n = context.l10n;
    const nobody = '';
    final picked = await showCatchSelectionSheet<String>(
      context: context,
      title: _name(l10n, guest),
      value: round.partnerOf(guest.uid) ?? nobody,
      items: [
        for (final other in guests)
          if (other.uid != guest.uid)
            CatchSelectionMenuItem(
              value: other.uid,
              label: _name(l10n, other),
              sublabel: round.partnerOf(other.uid) == guest.uid
                  ? null
                  : _with(l10n, other.uid),
            ),
        CatchSelectionMenuItem(
          value: nobody,
          label: l10n.eventSuccessOverridesNobody,
        ),
      ],
    );
    if (picked == null || !context.mounted) return;
    round.pair(guest.uid, picked == nobody ? null : picked);
    onChanged();
  }
}
