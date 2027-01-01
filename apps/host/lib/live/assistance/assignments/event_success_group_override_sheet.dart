import 'dart:async';

import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_draft.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_round_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventSuccessGroupOverrideSheet extends StatefulWidget {
  const EventSuccessGroupOverrideSheet({
    super.key,
    required this.assignments,
    required this.participantProfiles,
    this.onOverride,
  });

  final List<EventSuccessAssignment> assignments;
  final List<PublicProfile> participantProfiles;
  final Future<void> Function(List<EventSuccessGroupOverrideRound> rounds)?
  onOverride;

  @override
  State<EventSuccessGroupOverrideSheet> createState() =>
      _EventSuccessGroupOverrideSheetState();
}

class _EventSuccessGroupOverrideSheetState
    extends State<EventSuccessGroupOverrideSheet> {
  late final List<GroupOverrideRoundDraft> _rounds =
      eventSuccessGroupOverrideDrafts(widget.assignments);
  bool _isSaving = false;
  bool _tried = false;
  Object? _saveError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        for (final round in _rounds)
          EventSuccessGroupOverrideRoundSection(
            round: round,
            titled: _rounds.length > 1,
            guests: _guests,
            checked: _tried,
            onChanged: () {
              if (!_isSaving) setState(() => _saveError = null);
            },
          ),
      ],
      title: l10n.eventSuccessEventSuccessHostOverridesTitleEditGroups,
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
  String? get _problem {
    final l10n = context.l10n;
    if (_rounds.every((round) => round.groups.isEmpty)) {
      return l10n.eventSuccessEventSuccessHostOverridesVisiblecopyAddAtLeastOne;
    }
    final groups = [for (final round in _rounds) ...round.groups];
    if (groups.any((group) => group.label.trim().isEmpty)) {
      return l10n
          .eventSuccessEventSuccessHostOverridesVisiblecopyNameEveryGroup;
    }
    if (groups.any((group) => group.memberUids.isEmpty)) {
      return l10n
          .eventSuccessEventSuccessHostOverridesVisiblecopyAddAtLeastOne64c0b6;
    }
    return null;
  }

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
        EventSuccessGroupOverrideRound(
          roundIndex: round.roundIndex,
          groups: [
            for (final group in round.groups)
              EventSuccessGroupOverrideUnit(
                label: group.label.trim(),
                participantUids: group.memberUids.toList(),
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
