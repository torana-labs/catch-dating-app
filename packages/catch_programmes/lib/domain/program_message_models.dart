import 'package:catch_programmes/domain/program_models.dart';

/// What a planned program message is tied to on the planner board.
/// The server stores [deadline] as a date whose send time follows the
/// program's reply-by date, which every app version can read.
enum ProgramMessageAnchorKind { function, flight, date, deadline }

/// When a message tied to the reply-by date goes out, in minutes. The reply-by
/// date ends at 11:59 PM, so these are 10 AM a week, three days and one day
/// before it, and on the day.
const programDeadlineMessageOffsets = [-10919, -5159, -2279, -839];

/// The planner board's state for one planned message.
/// `on` is a staff alert that is waiting for something to happen, so it has
/// no send time.
/// `unsent` is over and reached nobody, because no host confirmed in time.
enum ProgramMessageState {
  draft,
  planned,
  next,
  on,
  sent,
  unsent,
  paused,
  done,
}

/// Who a planned message goes to, as the Message screen offers it.
enum ProgramMessageAudience { everyone, notReplied, coming, comingOrMaybe }

/// The WhatsApp templates a planned program message can send. Each value
/// is the server's template key.
enum ProgramMessageTemplate {
  functionStarting('program_function_starting'),
  getReady('program_get_ready'),
  transportReady('program_transport_ready'),
  rsvpReminder('program_rsvp_deadline_reminder');

  const ProgramMessageTemplate(this.key);

  final String key;

  /// How long before its function it goes out, unless the planner changes it.
  int get leadMinutes => switch (this) {
    functionStarting => -120,
    transportReady => -30,
    getReady || rsvpReminder => -1440,
  };

  static ProgramMessageTemplate? fromKey(String? key) =>
      values.where((value) => value.key == key).firstOrNull;
}

/// How loudly a staff alert shows. The names are the server's.
enum ProgramAlertLevel { info, warning, urgent }

/// What sets a staff alert off. The names are the server's.
enum ProgramAlertTrigger { lateArrivalAtHotel, flightDisrupted }

/// An alert to the program's own staff, in the app. It never goes to guests
/// and needs no WhatsApp number.
class ProgramStaffAlert {
  const ProgramStaffAlert({
    required this.duty,
    required this.level,
    required this.title,
    required this.initiation,
    required this.audience,
  });

  /// Tells the door staff that a guest reached their hotel after a function
  /// started. It covers every function, so one alert serves the program.
  factory ProgramStaffAlert.lateArrival({required String title}) {
    final duty = ProgramStaffDuty.functionCheckIn.name;
    return ProgramStaffAlert(
      duty: duty,
      level: ProgramAlertLevel.warning,
      title: title,
      initiation: {
        'kind': 'triggered',
        'triggerKind': ProgramAlertTrigger.lateArrivalAtHotel.name,
        'functionId': null,
      },
      audience: {'kind': 'staffDuty', 'duty': duty, 'scopeIds': null},
    );
  }

  /// The alert a moment holds, or null for a message to guests.
  static ProgramStaffAlert? fromMoment(Map<Object?, Object?> moment) {
    final action = requiredMap(moment['action'], 'action');
    if (action['kind'] != 'staffAttention') return null;
    return ProgramStaffAlert(
      duty: requiredString(action, 'duty'),
      level:
          nullableEnum(action['severity'], ProgramAlertLevel.values) ??
          ProgramAlertLevel.info,
      title: requiredString(action, 'titleTemplate'),
      initiation: requiredMap(
        moment['initiation'],
        'initiation',
      ).cast<String, Object?>(),
      audience: requiredMap(
        moment['audience'],
        'audience',
      ).cast<String, Object?>(),
    );
  }

  /// The staff duty it goes to, by its server name.
  final String duty;
  final ProgramAlertLevel level;

  /// What the staff member reads.
  final String title;

  /// When it goes and to whom, kept as stored so that changing the level
  /// changes nothing else.
  final Map<String, Object?> initiation;
  final Map<String, Object?> audience;

  /// Null for an alert set to a time.
  ProgramAlertTrigger? get trigger =>
      nullableEnum(initiation['triggerKind'], ProgramAlertTrigger.values);

  ProgramStaffDuty? get staffDuty =>
      nullableEnum(duty, ProgramStaffDuty.values);

  ProgramStaffAlert withLevel(ProgramAlertLevel level) => ProgramStaffAlert(
    duty: duty,
    level: level,
    title: title,
    initiation: initiation,
    audience: audience,
  );

  /// The `upsertOrganizerMoment` action.
  Map<String, Object?> actionJson() => {
    'kind': 'staffAttention',
    'duty': duty,
    'severity': level.name,
    'titleTemplate': title,
  };
}

/// One program moment as the planner board shows it: the moment's own
/// fields plus its plan summary from `organizerMomentViews`.
class ProgramPlannedMessage {
  const ProgramPlannedMessage({
    required this.momentId,
    required this.name,
    required this.revision,
    required this.anchorKind,
    required this.anchorId,
    required this.state,
    required this.sentCount,
    required this.nextRunAt,
    required this.scheduledAt,
    required this.offsetMinutes,
    required this.audience,
    required this.audienceFunctionId,
    required this.template,
    this.alert,
    this.unconfirmedCount = 0,
  });

  final String momentId;
  final String name;
  final int revision;
  final ProgramMessageAnchorKind anchorKind;
  final String? anchorId;
  final ProgramMessageState state;
  final int sentCount;

  /// Messages not sent because no host confirmed in time that these guests
  /// agreed to WhatsApp.
  final int unconfirmedCount;
  final DateTime? nextRunAt;

  /// The fixed send time of a date message.
  final DateTime? scheduledAt;

  /// Minutes from the function or flight; negative fires before it.
  final int? offsetMinutes;
  final ProgramMessageAudience? audience;
  final String? audienceFunctionId;
  final ProgramMessageTemplate? template;

  /// Set when this goes to staff, not guests; [audience] and [template] are
  /// null then.
  final ProgramStaffAlert? alert;

  /// The time to show: the next run, else the fixed date.
  DateTime? get when => nextRunAt ?? scheduledAt;
}

/// Absent from views written earlier.
int _unconfirmed(Map<Object?, Object?> plan) =>
    switch (plan['unconfirmedCount']) {
      final int count => count,
      _ => 0,
    };

/// A program's planned messages, soonest first.
class ProgramPlannedMessages {
  const ProgramPlannedMessages({required this.messages});

  /// The program's `organizerMomentViews` rows: each moment and its plan
  /// summary. The board state that compares moments is worked out here: the
  /// armed moment with the soonest planned run is next (ties by id), an armed
  /// moment with sends and nothing planned has sent, and a done moment that
  /// sent anything has sent.
  factory ProgramPlannedMessages.fromViews(List<Map<Object?, Object?>> rows) {
    String? nextId;
    int? nextAt;
    for (final row in rows) {
      final moment = requiredMap(row['moment'], 'moment');
      final due = requiredMap(row['plan'], 'plan')['nextRunAtMillis'];
      final id = requiredString(moment, 'momentId');
      if (moment['status'] != 'armed' || due is! int) continue;
      if (nextAt == null ||
          due < nextAt ||
          (due == nextAt && id.compareTo(nextId!) < 0)) {
        nextAt = due;
        nextId = id;
      }
    }
    return ProgramPlannedMessages._sorted([
      for (final row in rows)
        () {
          final moment = requiredMap(row['moment'], 'moment');
          final plan = requiredMap(row['plan'], 'plan');
          final id = requiredString(moment, 'momentId');
          final sent = requiredInt(plan, 'sentCount');
          final due = plan['nextRunAtMillis'];
          final state = switch (moment['status']) {
            'draft' => ProgramMessageState.draft,
            'paused' => ProgramMessageState.paused,
            _ when due == null && sent == 0 && _unconfirmed(plan) > 0 =>
              ProgramMessageState.unsent,
            'done' =>
              sent > 0 ? ProgramMessageState.sent : ProgramMessageState.done,
            _ when ProgramStaffAlert.fromMoment(moment)?.trigger != null =>
              ProgramMessageState.on,
            _ when id == nextId => ProgramMessageState.next,
            _ when due == null && sent > 0 => ProgramMessageState.sent,
            _ => ProgramMessageState.planned,
          };
          return _message(moment, plan, state);
        }(),
    ]);
  }

  factory ProgramPlannedMessages._sorted(List<ProgramPlannedMessage> messages) {
    messages.sort((a, b) {
      final left = a.when;
      final right = b.when;
      if (left == null || right == null) {
        return left == null ? (right == null ? 0 : 1) : -1;
      }
      return left.compareTo(right);
    });
    return ProgramPlannedMessages(messages: List.unmodifiable(messages));
  }

  final List<ProgramPlannedMessage> messages;

  /// Whether an alert for [trigger] is here, on or off.
  bool hasAlert(ProgramAlertTrigger trigger) =>
      messages.any((message) => message.alert?.trigger == trigger);

  /// How many are still to go out. An alert waits for something to happen,
  /// so it is not counted.
  int get plannedCount => messages
      .where(
        (message) =>
            message.state == ProgramMessageState.planned ||
            message.state == ProgramMessageState.next,
      )
      .length;

  ProgramPlannedMessage? get next => messages
      .where((message) => message.state == ProgramMessageState.next)
      .firstOrNull;
}

ProgramPlannedMessage _message(
  Map<Object?, Object?> moment,
  Map<Object?, Object?> plan,
  ProgramMessageState state,
) {
  final initiation = requiredMap(moment['initiation'], 'initiation');
  final audience = requiredMap(moment['audience'], 'audience');
  final action = requiredMap(moment['action'], 'action');
  final anchor = requiredMap(plan['anchor'], 'anchor');
  final at = initiation['atMillis'];
  final offset = initiation['offsetMinutes'];
  return ProgramPlannedMessage(
    momentId: requiredString(moment, 'momentId'),
    name: requiredString(moment, 'name'),
    revision: requiredInt(moment, 'revision'),
    anchorKind: initiation['anchorKind'] == 'rsvpDeadline'
        ? ProgramMessageAnchorKind.deadline
        : nullableEnum(anchor['kind'], ProgramMessageAnchorKind.values)!,
    anchorId: anchor['id'] as String?,
    state: state,
    sentCount: requiredInt(plan, 'sentCount'),
    unconfirmedCount: _unconfirmed(plan),
    nextRunAt: nullableDateTime(plan['nextRunAtMillis']),
    scheduledAt: initiation['kind'] == 'scheduled'
        ? nullableDateTime(at)
        : null,
    offsetMinutes: offset is int ? offset : null,
    audience: switch (audience['kind']) {
      'households' when audience['rsvpPendingOnly'] == true =>
        ProgramMessageAudience.notReplied,
      'households' => ProgramMessageAudience.everyone,
      'functionGuests'
          when (audience['rsvp'] as List<Object?>? ?? const []).contains(
            'maybe',
          ) =>
        ProgramMessageAudience.comingOrMaybe,
      'functionGuests' => ProgramMessageAudience.coming,
      _ => null,
    },
    audienceFunctionId: audience['functionId'] as String?,
    template: ProgramMessageTemplate.fromKey(action['templateId'] as String?),
    alert: ProgramStaffAlert.fromMoment(moment),
  );
}

/// A planned message the planner is writing, before it is saved.
class ProgramMessageDraft {
  const ProgramMessageDraft({
    required this.anchorKind,
    required this.anchorId,
    required this.offsetMinutes,
    required this.scheduledAt,
    required this.audience,
    required this.template,
    required this.name,
    this.audienceFunctionId,
  });

  final ProgramMessageAnchorKind anchorKind;

  /// The function or travel leg; null for a date or the reply-by date.
  final String? anchorId;
  final int offsetMinutes;

  /// The send time of a date message.
  final DateTime? scheduledAt;
  final ProgramMessageAudience audience;
  final ProgramMessageTemplate template;
  final String name;

  /// Whose guests get a flight or date message, when it goes to the guests
  /// coming to a function. A function message goes to its own.
  final String? audienceFunctionId;

  /// The function whose guests get it.
  String? get guestsFunctionId =>
      anchorKind == ProgramMessageAnchorKind.function
      ? anchorId
      : audienceFunctionId;

  /// Whether [audience] is the guests of one function.
  bool get goesToFunctionGuests => switch (audience) {
    ProgramMessageAudience.coming ||
    ProgramMessageAudience.comingOrMaybe => true,
    ProgramMessageAudience.everyone ||
    ProgramMessageAudience.notReplied => false,
  };

  /// Whether it goes out earlier to guests at hotels farther from the
  /// function: it says their car is leaving.
  bool get leavesByHotel =>
      template == ProgramMessageTemplate.transportReady &&
      anchorKind == ProgramMessageAnchorKind.function &&
      goesToFunctionGuests;

  /// Whether it goes out during quiet hours: cars leaving within three hours,
  /// as the server's `isTimeCriticalMoment` decides.
  bool get goesOutAtNight => leavesByHotel && offsetMinutes >= -180;

  bool get isComplete =>
      (!goesToFunctionGuests || guestsFunctionId != null) &&
      switch (anchorKind) {
        ProgramMessageAnchorKind.date => scheduledAt != null,
        ProgramMessageAnchorKind.deadline => true,
        _ => anchorId != null,
      };

  /// The `upsertOrganizerMoment` initiation.
  Map<String, Object?> initiationJson() => switch (anchorKind) {
    ProgramMessageAnchorKind.date => {
      'kind': 'scheduled',
      'atMillis': scheduledAt!.millisecondsSinceEpoch,
    },
    ProgramMessageAnchorKind.function => {
      'kind': 'anchored',
      'anchorKind': 'functionStart',
      'anchorId': anchorId,
      'offsetMinutes': offsetMinutes,
    },
    ProgramMessageAnchorKind.flight => {
      'kind': 'anchored',
      'anchorKind': 'travelLegTime',
      'anchorId': anchorId,
      'offsetMinutes': offsetMinutes,
    },
    ProgramMessageAnchorKind.deadline => {
      'kind': 'anchored',
      'anchorKind': 'rsvpDeadline',
      'anchorId': null,
      'offsetMinutes': offsetMinutes,
    },
  };

  /// The `upsertOrganizerMoment` audience. Only a complete draft has one:
  /// guests coming to something need a function.
  Map<String, Object?> audienceJson() => goesToFunctionGuests
      ? {
          'kind': 'functionGuests',
          'functionId': guestsFunctionId!,
          'rsvp': [
            'attending',
            if (audience == ProgramMessageAudience.comingOrMaybe) 'maybe',
          ],
          'householdDedupe': true,
          'travelTimeLead': leavesByHotel,
        }
      : {
          'kind': 'households',
          'rsvpPendingOnly': audience == ProgramMessageAudience.notReplied,
        };

  Map<String, Object?> anchorJson() => switch (anchorKind) {
    ProgramMessageAnchorKind.date || ProgramMessageAnchorKind.deadline => {
      'kind': ProgramMessageAnchorKind.date.name,
      'id': null,
    },
    _ => {'kind': anchorKind.name, 'id': anchorId},
  };
}

/// A message worth planning that the program does not have yet; [function] is
/// null when it goes out on a date.
typedef ProgramReadyMessage = ({
  ProgramMessageTemplate template,
  OrganizerFunctionDetail? function,
});

/// How many ready-made messages show at once; more follow as they are planned.
const programReadyMessageLimit = 6;

/// The messages [planned] lacks: one asking for replies, then for each function
/// still to come a reminder that it starts soon, what to wear when it has a
/// dress code, and that the cars are leaving when a guest hotel in [hotels] is
/// not its venue.
List<ProgramReadyMessage> programReadyMessages(
  ProgramPlannedMessages planned,
  List<OrganizerFunctionDetail> functions,
  DateTime now, {
  List<ProgramHotel> hotels = const [],
}) {
  bool has(ProgramMessageTemplate template, [String? functionId]) =>
      planned.messages.any(
        (message) =>
            message.template == template &&
            (functionId == null || message.anchorId == functionId),
      );
  final coming = [
    for (final function in functions)
      if (function.status == ProgramFunctionStatus.scheduled &&
          function.startsAt.isAfter(now))
        function,
  ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  return [
    if (coming.isNotEmpty && !has(ProgramMessageTemplate.rsvpReminder))
      (template: ProgramMessageTemplate.rsvpReminder, function: null),
    for (final function in coming) ...[
      if ((function.dressCode ?? '').trim().isNotEmpty &&
          !has(ProgramMessageTemplate.getReady, function.functionId))
        (template: ProgramMessageTemplate.getReady, function: function),
      if (hotels.any((hotel) => !_sameVenue(hotel.name, function.venueName)) &&
          !has(ProgramMessageTemplate.transportReady, function.functionId))
        (template: ProgramMessageTemplate.transportReady, function: function),
      if (!has(ProgramMessageTemplate.functionStarting, function.functionId))
        (template: ProgramMessageTemplate.functionStarting, function: function),
    ],
  ].take(programReadyMessageLimit).toList(growable: false);
}

bool _sameVenue(String hotel, String venue) =>
    hotel.trim().toLowerCase() == venue.trim().toLowerCase();
