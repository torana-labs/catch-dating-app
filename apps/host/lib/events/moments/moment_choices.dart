import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/events/moments/moment_notifications.dart';
import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';

/// What a message can name, as lists to pick from: a program's functions and
/// places, the number that sends it and the messages it can send. An event has
/// none of these.
///
/// A list is empty until [program] or [setup] is read. Something a saved
/// message names that has gone since stays in its list, and says so.
class MomentChoices {
  const MomentChoices(this._l10n, {required this.program, required this.setup});

  final AppLocalizations _l10n;
  final OrganizerProgramDetail? program;
  final HostMessagingSetup? setup;

  List<CatchSelectionMenuItem<String>> functions(String? kept) => _with(
    [?kept],
    [
      for (final function
          in program?.functions ?? const <OrganizerFunctionDetail>[])
        if (function.status != ProgramFunctionStatus.cancelled)
          CatchSelectionMenuItem(
            value: function.functionId,
            label: function.name,
          ),
    ],
    read: program != null,
  );

  /// Where a duty can be held: at a function, a pickup point or a hotel.
  List<CatchSelectionMenuItem<String>> places(Iterable<String> kept) =>
      _with(kept, [
        ...functions(null),
        for (final point in program?.pickupPoints ?? const <ProgramStation>[])
          CatchSelectionMenuItem(
            value: point.pickupPointId,
            label: point.label,
          ),
        for (final hotel in program?.hotels ?? const <ProgramHotel>[])
          CatchSelectionMenuItem(value: hotel.hotelId, label: hotel.name),
      ], read: program != null);

  List<CatchSelectionMenuItem<String>> numbers(String? kept) => _with(
    [?kept],
    [
      if (setup?.connection case final connection?)
        CatchSelectionMenuItem(
          value: connection.connectionId,
          label:
              connection.displayPhoneNumber ??
              connection.verifiedName ??
              _l10n.hostMomentNumber,
        ),
    ],
    read: setup != null,
  );

  List<CatchSelectionMenuItem<String>> get templates => [
    for (final template in ProgramMessageTemplate.values)
      CatchSelectionMenuItem(
        value: template.key,
        label: hostProgramMessageTemplateLabel(_l10n, template),
      ),
  ];

  /// What a push can be; [kept] is the kind a saved message has.
  List<CatchSelectionMenuItem<String>> notifications(
    OrganizerMomentScope scope,
    String? kept,
  ) => _with(
    [?kept],
    [
      for (final kind in MomentNotification.forScope(scope))
        CatchSelectionMenuItem(value: kind.name, label: kind.label(_l10n)),
    ],
    read: true,
  );

  List<CatchSelectionMenuItem<String>> _with(
    Iterable<String> kept,
    List<CatchSelectionMenuItem<String>> known, {
    required bool read,
  }) => [
    ...known,
    if (read)
      for (final id in kept)
        if (!known.any((item) => item.value == id))
          CatchSelectionMenuItem(value: id, label: _l10n.hostMomentGone),
  ];
}

/// What a message about [scope] can be timed by, go to and do. The server
/// takes functions, journeys, households and WhatsApp for a program only;
/// [kept] is what the message has now. The time of one guest's journey can only
/// be kept, never picked.
List<OrganizerMomentAnchorKind> momentAnchors(
  OrganizerMomentScope scope,
  Set<OrganizerMomentAnchorKind?> kept,
) => _forScope(
  scope,
  [
    for (final kind in OrganizerMomentAnchorKind.values)
      if (kind != OrganizerMomentAnchorKind.travelLegTime ||
          kept.contains(kind))
        kind,
  ],
  kept,
  const {
    OrganizerMomentAnchorKind.scopeStart,
    OrganizerMomentAnchorKind.scopeEnd,
  },
);

List<OrganizerMomentAudienceKind> momentAudiences(
  OrganizerMomentScope scope,
  Set<OrganizerMomentAudienceKind?> kept,
) => _forScope(scope, OrganizerMomentAudienceKind.values, kept, const {
  OrganizerMomentAudienceKind.subject,
  OrganizerMomentAudienceKind.eventParticipants,
  OrganizerMomentAudienceKind.staffDuty,
});

List<OrganizerMomentActionKind> momentActions(
  OrganizerMomentScope scope,
  Set<OrganizerMomentActionKind?> kept,
) => _forScope(scope, OrganizerMomentActionKind.values, kept, const {
  OrganizerMomentActionKind.push,
  OrganizerMomentActionKind.staffAttention,
});

List<T> _forScope<T>(
  OrganizerMomentScope scope,
  List<T> all,
  Set<T?> kept,
  Set<T> event,
) => scope.kind == OrganizerMomentScopeKind.program
    ? all
    : [
        for (final kind in all)
          if (event.contains(kind) || kept.contains(kind)) kind,
      ];
