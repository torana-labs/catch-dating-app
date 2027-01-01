import 'dart:async';

import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_draft.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_round_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventSuccessRotationOverrideSheet extends StatefulWidget {
  const EventSuccessRotationOverrideSheet({
    super.key,
    required this.assignments,
    required this.participantProfiles,
    this.onOverride,
  });

  final List<EventSuccessAssignment> assignments;
  final List<PublicProfile> participantProfiles;
  final Future<void> Function(List<EventSuccessRotationOverrideRound> rounds)?
  onOverride;

  @override
  State<EventSuccessRotationOverrideSheet> createState() =>
      _EventSuccessRotationOverrideSheetState();
}

class _EventSuccessRotationOverrideSheetState
    extends State<EventSuccessRotationOverrideSheet> {
  late final List<RotationOverrideRoundDraft> _rounds =
      eventSuccessRotationOverrideDrafts(widget.assignments);
  bool _isSaving = false;
  bool _tried = false;
  Object? _saveError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        for (final round in _rounds)
          EventSuccessRotationOverrideRoundSection(
            round: round,
            titled: _rounds.length > 1,
            guests: _guests,
            onChanged: () {
              if (!_isSaving) setState(() => _saveError = null);
            },
          ),
      ],
      title: l10n.eventSuccessEventSuccessHostOverridesTitleEditRotations,
      error: switch (_saveError) {
        final error? => appErrorMessage(
          error,
          l10n: l10n,
          context: AppErrorContext.event,
        ),
        null => _tried ? _problem : null,
      },
      primary: CatchDockAction(
        label: l10n.eventSuccessEventSuccessHostOverridesLabelSaveOverrides,
        loading: _isSaving,
        onPressed: widget.onOverride == null ? null : _save,
      ),
    );
  }

  /// Everyone in these groups, in the order a host looks for them.
  late final List<EventSuccessAssignmentGuest> _guests =
      eventSuccessAssignmentGuests(
        widget.assignments,
        widget.participantProfiles,
      );

  /// What still has to be put right, once the host tried to save.
  String? get _problem => _rounds.every((round) => round.pairings.isEmpty)
      ? context
            .l10n
            .eventSuccessEventSuccessHostOverridesVisiblecopyAddAtLeastOne76e783
      : null;

  void _save() {
    if (_problem != null) {
      setState(() => _tried = true);
      return;
    }
    unawaited(_saveOverrides(context));
  }

  Future<void> _saveOverrides(BuildContext context) async {
    final overrideRounds = [
      for (final round in _rounds)
        EventSuccessRotationOverrideRound(
          roundIndex: round.roundIndex,
          pairings: [
            for (final pair in round.pairings)
              EventSuccessRotationOverridePair(
                uidA: pair.uidA,
                uidB: pair.uidB,
              ),
          ],
        ),
    ];
    final saveOverrides = widget.onOverride;
    if (saveOverrides == null) return;
    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    var saved = false;
    try {
      await saveOverrides(overrideRounds);
      saved = true;
      if (context.mounted) Navigator.of(context).pop();
    } catch (error) {
      if (context.mounted) {
        setState(() => _saveError = error);
      }
    } finally {
      if (context.mounted && !saved) {
        setState(() => _isSaving = false);
      }
    }
  }
}
