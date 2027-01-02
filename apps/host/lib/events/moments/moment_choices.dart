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

/// Which of an event's guests a message goes to, by the status of their
/// booking: checking in turns `signedUp` into `attended`.
enum MomentGuests {
  everyone(['signedUp', 'attended']),
  came(['attended']),
  notYet(['signedUp']);

  const MomentGuests(this.statuses);

  /// The guests a saved message goes to; everyone for a new one.
  factory MomentGuests.of(List<String>? saved) =>
      switch ((saved?.contains('signedUp'), saved?.contains('attended'))) {
        (false, true) => came,
        (true, false) => notYet,
        _ => everyone,
      };

  final List<String> statuses;

  String label(AppLocalizations l) => switch (this) {
    everyone => l.hostMomentGuestsEveryone,
    came => l.hostMomentGuestsCame,
    notYet => l.hostMomentGuestsNotYet,
  };
}

/// What can start a message about [scope]. Only a program has guests whose
/// journeys set one off.
List<OrganizerMomentInitiationKind> momentInitiations(
  OrganizerMomentScope scope,
) => [
  for (final kind in OrganizerMomentInitiationKind.values)
    if (_isProgram(scope) || kind != OrganizerMomentInitiationKind.triggered)
      kind,
];

/// What a message about [scope] can be timed by. An event has no functions and
/// no journeys; [kept] is what the message has now. The time of one guest's
/// journey can only be kept, never picked.
List<OrganizerMomentAnchorKind> momentAnchors(
  OrganizerMomentScope scope,
  Set<OrganizerMomentAnchorKind?> kept,
) => [
  for (final kind in OrganizerMomentAnchorKind.values)
    if (kept.contains(kind) ||
        switch (kind) {
          OrganizerMomentAnchorKind.scopeStart ||
          OrganizerMomentAnchorKind.scopeEnd => true,
          OrganizerMomentAnchorKind.travelLegTime => false,
          _ => _isProgram(scope),
        })
      kind,
];

/// Who a message about [scope] can go to. The one guest something happened to
/// is there only when that [initiation] starts it.
List<OrganizerMomentAudienceKind> momentAudiences(
  OrganizerMomentScope scope,
  OrganizerMomentInitiationKind initiation,
) => [
  if (_isProgram(scope)) ...[
    OrganizerMomentAudienceKind.functionGuests,
    OrganizerMomentAudienceKind.households,
  ] else
    OrganizerMomentAudienceKind.eventParticipants,
  OrganizerMomentAudienceKind.staffDuty,
  if (initiation == OrganizerMomentInitiationKind.triggered)
    OrganizerMomentAudienceKind.subject,
];

/// Whether a message is for one person or for everyone. One a host starts is
/// for everyone; one to the guest it is about is for that guest.
List<OrganizerMomentSense> momentSenses(
  OrganizerMomentInitiationKind initiation,
  OrganizerMomentAudienceKind audience,
) => [
  if (initiation != OrganizerMomentInitiationKind.manual)
    OrganizerMomentSense.individual,
  if (audience != OrganizerMomentAudienceKind.subject)
    OrganizerMomentSense.audience,
];

/// What a message to [audience] can do and still reach them: guests of an event
/// have the app, a program's guests have a phone number, and only staff get
/// alerts. [kept] is what the saved message does.
List<OrganizerMomentActionKind> momentActions(
  OrganizerMomentAudienceKind audience, {
  OrganizerMomentActionKind? kept,
}) {
  final reaching = switch (audience) {
    OrganizerMomentAudienceKind.eventParticipants => const [
      OrganizerMomentActionKind.push,
    ],
    OrganizerMomentAudienceKind.staffDuty => const [
      OrganizerMomentActionKind.push,
      OrganizerMomentActionKind.staffAttention,
    ],
    OrganizerMomentAudienceKind.functionGuests ||
    OrganizerMomentAudienceKind.households ||
    OrganizerMomentAudienceKind.subject => const [
      OrganizerMomentActionKind.sendTemplate,
    ],
  };
  return [...reaching, if (!reaching.contains(kept)) ?kept];
}

bool _isProgram(OrganizerMomentScope scope) =>
    scope.kind == OrganizerMomentScopeKind.program;
