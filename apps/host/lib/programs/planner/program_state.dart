import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_programmes/domain/program_calendar.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

enum HostProgramStatus { loading, error, ready }

/// One planner read's status: a failure reads as an error, as before, even
/// when an older value is still held; otherwise data is ready.
HostProgramStatus hostProgramStatusOf<T>(CatchAsyncState<T> read) {
  if (read.error != null) return HostProgramStatus.error;
  return read.hasData ? HostProgramStatus.ready : HostProgramStatus.loading;
}

/// One guest's answer for one function.
enum HostProgramReply { coming, maybe, declined, noReply, notInvited }

/// What a household's cell in the reply grid says.
enum HostProgramCellKind { everyone, some, maybe, noReply, none, notInvited }

/// A household's answer for one function: how many of its invited members
/// are coming, out of how many were invited.
@immutable
class HostProgramCell {
  const HostProgramCell({
    required this.kind,
    required this.coming,
    required this.invited,
    this.noReply = 0,
  });

  final HostProgramCellKind kind;
  final int coming;
  final int invited;

  /// How many of those invited have not answered.
  final int noReply;
}

/// One household with its members, the side and groups it belongs to, and
/// its answer for each function that takes place, in schedule order.
@immutable
class HostProgramHousehold {
  const HostProgramHousehold({
    required this.id,
    required this.label,
    required this.members,
    required this.groups,
    required this.cells,
    required this.replied,
    this.revision = 1,
    this.contactGuestId,
  });

  final String id;
  final String label;
  final List<ProgramGuestRow> members;

  /// Group labels (side first), such as "Aditi's side".
  final List<String> groups;
  final List<HostProgramCell> cells;

  /// Every invited member has answered every function.
  final bool replied;
  final int revision;

  /// The member its link goes to; null when no member was chosen.
  final String? contactGuestId;

  /// The member to call: the chosen contact, or else the first member with a
  /// phone number.
  ProgramGuestRow? get contact {
    final chosen = members
        .where((member) => member.guestId == contactGuestId)
        .firstOrNull;
    if (chosen?.phoneE164 != null) return chosen;
    return members.where((member) => member.phoneE164 != null).firstOrNull;
  }
}

/// One function's answers across the guest list.
@immutable
class HostProgramFunctionReplies {
  const HostProgramFunctionReplies({
    this.invited = 0,
    this.coming = 0,
    this.maybe = 0,
    this.declined = 0,
    this.noReply = 0,
    this.people = 0,
  });

  final int invited;
  final int coming;

  /// Those coming with everyone they bring, as the door and the caterer count.
  final int people;
  final int maybe;
  final int declined;
  final int noReply;
}

/// The guest list filters on the Guests view.
enum HostProgramGuestFilter { all, noReply }

/// How the Guests view lists guests: each person, or by household.
enum HostProgramGuestLayout { people, households }

/// One guest on the people list, with their household and their answer for
/// each function in schedule order.
@immutable
class HostProgramPerson {
  const HostProgramPerson({
    required this.guest,
    required this.replies,
    required this.groups,
    this.household,
  });

  final ProgramGuestRow guest;
  final List<HostProgramReply> replies;

  /// Group labels (side first), such as "Aditi's side".
  final List<String> groups;

  /// The household's name.
  final String? household;

  /// Every function they are invited to has an answer.
  bool get replied => !replies.contains(HostProgramReply.noReply);
}

/// People with no household who may be one: they share a phone number, or
/// a last name. Only ever offered; nobody is grouped until a host says so.
@immutable
class HostProgramHouseholdSuggestion {
  const HostProgramHouseholdSuggestion({
    required this.guests,
    required this.lastName,
  });

  final List<ProgramGuestRow> guests;

  /// The last name all of them share, when they do.
  final String? lastName;
}

/// The program the planner works on: its settings, schedule, pickup
/// points and hotels from `getOrganizerProgram`, and its guests,
/// households, groups and function answers from `listProgramGuests`.
@immutable
class HostProgramState {
  const HostProgramState({
    required this.status,
    this.detail,
    this.guests,
    this.error,
  });

  const HostProgramState.loading()
    : status = HostProgramStatus.loading,
      detail = null,
      guests = null,
      error = null;

  /// The shape of a program page while it loads, never shown as text.
  static final sample = HostProgramState(
    status: HostProgramStatus.ready,
    detail: OrganizerProgramDetail(
      program: OrganizerProgramSettings(
        programId: '',
        organizerId: '',
        kind: ProgramKind.wedding,
        title: CatchSkeleton.sampleRecordTitle,
        timezone: 'Asia/Kolkata',
        status: ProgramStatus.active,
        startsAt: DateTime(2026),
        endsAt: DateTime(2026, 1, 3),
        capabilities: const [],
        revision: 0,
      ),
      functions: [
        for (var index = 0; index < 4; index++)
          OrganizerFunctionDetail(
            functionId: 'loading-$index',
            name: CatchSkeleton.sampleMetadataText,
            // Far enough apart that the schedule finds nothing to warn about.
            startsAt: DateTime(2026, 1, 1 + index ~/ 2, 10 + index % 2 * 8),
            endsAt: DateTime(2026, 1, 1 + index ~/ 2, 12 + index % 2 * 8),
            venueName: CatchSkeleton.sampleLocationText,
            status: ProgramFunctionStatus.scheduled,
            invitationMode: 'allGuests',
            checkInEnabled: false,
            revision: 0,
          ),
      ],
      pickupPoints: const [],
      hotels: const [],
      counts: const {'guests': 200, 'households': 80},
    ),
    guests: ProgramGuestListPage(
      programId: '',
      groups: const [],
      households: const [
        ProgramHouseholdRow(
          householdId: 'loading',
          label: CatchSkeleton.sampleMetadataText,
          memberGuestIds: ['loading-0', 'loading-1', 'loading-2', 'loading-3'],
          revision: 0,
        ),
      ],
      functionGuests: const [],
      guests: [
        for (var index = 0; index < 6; index++)
          ProgramGuestRow(
            guestId: 'loading-$index',
            displayName: CatchSkeleton.samplePersonName,
            groupIds: const [],
            invitationStatus: 'invited',
            rsvpStatus: 'pending',
            revision: 0,
          ),
      ],
    ),
  );

  final HostProgramStatus status;

  /// [status] for a page that needs the guest list too.
  HostProgramStatus get guestsStatus =>
      status != HostProgramStatus.ready || guests != null
      ? status
      : error != null
      ? HostProgramStatus.error
      : HostProgramStatus.loading;
  final OrganizerProgramDetail? detail;

  /// Null while the guest list is still on its way (the schedule shows
  /// without answers).
  final ProgramGuestListPage? guests;
  final Object? error;

  OrganizerProgramSettings? get program => detail?.program;

  /// Functions in schedule order.
  List<OrganizerFunctionDetail> get functions {
    final functions = [...?detail?.functions]
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return functions;
  }

  /// The functions that take place, in schedule order: nobody owes an answer
  /// for one that is off.
  List<OrganizerFunctionDetail> get answered => [
    for (final function in functions)
      if (function.status != ProgramFunctionStatus.cancelled) function,
  ];

  /// The schedule's days, each with its functions in order.
  List<(DateTime, List<OrganizerFunctionDetail>)> get days {
    final byDay = <DateTime, List<OrganizerFunctionDetail>>{};
    for (final function in functions) {
      final start = function.startsAt;
      byDay
          .putIfAbsent(DateTime(start.year, start.month, start.day), () => [])
          .add(function);
    }
    return [for (final entry in byDay.entries) (entry.key, entry.value)];
  }

  OrganizerFunctionDetail? function(String functionId) =>
      functions.where((f) => f.functionId == functionId).firstOrNull;

  int count(String key) => detail?.counts[key] ?? 0;

  Map<(String, String), ProgramFunctionGuestRow> get _rows => {
    for (final row
        in guests?.functionGuests ?? const <ProgramFunctionGuestRow>[])
      (row.guestId, row.functionId): row,
  };

  /// A guest's answer for a function. An everyone function invites a guest
  /// who has no row.
  HostProgramReply reply(
    ProgramGuestRow guest,
    OrganizerFunctionDetail function, [
    Map<(String, String), ProgramFunctionGuestRow>? rows,
  ]) {
    final row = (rows ?? _rows)[(guest.guestId, function.functionId)];
    final invited = row?.invited ?? !function.isSelectedGuests;
    if (!invited) return HostProgramReply.notInvited;
    return switch (row?.rsvpStatus) {
      'attending' => HostProgramReply.coming,
      'maybe' => HostProgramReply.maybe,
      'declined' => HostProgramReply.declined,
      _ => HostProgramReply.noReply,
    };
  }

  HostProgramFunctionReplies replies(OrganizerFunctionDetail function) {
    final rows = _rows;
    var invited = 0, coming = 0, maybe = 0, declined = 0, noReply = 0;
    var people = 0;
    for (final guest in guests?.guests ?? const <ProgramGuestRow>[]) {
      switch (reply(guest, function, rows)) {
        case HostProgramReply.notInvited:
          continue;
        case HostProgramReply.coming:
          coming++;
          people += rows[(guest.guestId, function.functionId)]?.partySize ?? 1;
        case HostProgramReply.maybe:
          maybe++;
        case HostProgramReply.declined:
          declined++;
        case HostProgramReply.noReply:
          noReply++;
      }
      invited++;
    }
    return HostProgramFunctionReplies(
      invited: invited,
      coming: coming,
      maybe: maybe,
      declined: declined,
      noReply: noReply,
      people: people,
    );
  }

  /// Every household in label order, with its cells for [functions].
  List<HostProgramHousehold> get households {
    final page = guests;
    if (page == null) return const [];
    final rows = _rows;
    final schedule = answered;
    final guestById = {for (final guest in page.guests) guest.guestId: guest};
    final households = <HostProgramHousehold>[];
    for (final household in page.households) {
      final members = [
        for (final id in household.memberGuestIds) ?guestById[id],
      ];
      var replied = true;
      final cells = <HostProgramCell>[];
      for (final function in schedule) {
        var invited = 0, coming = 0, maybe = 0, pending = 0;
        for (final member in members) {
          switch (reply(member, function, rows)) {
            case HostProgramReply.notInvited:
              continue;
            case HostProgramReply.coming:
              coming++;
            case HostProgramReply.maybe:
              maybe++;
            case HostProgramReply.noReply:
              pending++;
            case HostProgramReply.declined:
              break;
          }
          invited++;
        }
        if (pending > 0) replied = false;
        cells.add(
          HostProgramCell(
            kind: invited == 0
                ? HostProgramCellKind.notInvited
                : coming == invited
                ? HostProgramCellKind.everyone
                : coming > 0
                ? HostProgramCellKind.some
                : maybe > 0
                ? HostProgramCellKind.maybe
                : pending > 0
                ? HostProgramCellKind.noReply
                : HostProgramCellKind.none,
            coming: coming,
            invited: invited,
            noReply: pending,
          ),
        );
      }
      households.add(
        HostProgramHousehold(
          id: household.householdId,
          label: household.label,
          members: members,
          groups: _groupLabels({
            for (final member in members) ...member.groupIds,
          }),
          cells: cells,
          replied: replied,
          revision: household.revision,
          contactGuestId: household.contactGuestId,
        ),
      );
    }
    households.sort((a, b) => a.label.compareTo(b.label));
    return households;
  }

  List<String> _groupLabels(Set<String> ids) {
    final rows = [
      for (final group in guests?.groups ?? const <ProgramGuestGroupRow>[])
        if (ids.contains(group.groupId)) group,
    ]..sort((a, b) => _groupRank(a).compareTo(_groupRank(b)));
    return [for (final row in rows) row.label];
  }

  /// Every guest by name, with their household and answers.
  List<HostProgramPerson> get people {
    final page = guests;
    if (page == null) return const [];
    final rows = _rows;
    final schedule = answered;
    final labels = {
      for (final household in page.households)
        for (final id in household.memberGuestIds) id: household.label,
    };
    return [
      for (final guest in page.guests)
        HostProgramPerson(
          guest: guest,
          household: labels[guest.guestId],
          groups: _groupLabels(guest.groupIds.toSet()),
          replies: [
            for (final function in schedule) reply(guest, function, rows),
          ],
        ),
    ]..sort(
      (a, b) => a.guest.displayName.toLowerCase().compareTo(
        b.guest.displayName.toLowerCase(),
      ),
    );
  }

  List<HostProgramPerson> filteredPeople(HostProgramGuestFilter filter) =>
      switch (filter) {
        HostProgramGuestFilter.all => people,
        HostProgramGuestFilter.noReply =>
          people.where((person) => !person.replied).toList(),
      };

  /// Households to offer for the guests who have none, largest first.
  List<HostProgramHouseholdSuggestion> get householdSuggestions {
    final byPhone = <String, List<ProgramGuestRow>>{};
    final byName = <String, List<ProgramGuestRow>>{};
    final open = unaffiliated;
    for (final guest in open) {
      if (guest.phoneE164 case final phone?) {
        byPhone.putIfAbsent(phone, () => []).add(guest);
      }
    }
    final placed = <String>{};
    final found = <List<ProgramGuestRow>>[];
    void take(Iterable<List<ProgramGuestRow>> sets) {
      for (final set in sets) {
        if (set.length < 2 || set.length > 50) continue;
        found.add(set);
        placed.addAll([for (final guest in set) guest.guestId]);
      }
    }

    take(byPhone.values);
    for (final guest in open) {
      if (placed.contains(guest.guestId)) continue;
      if (_lastName(guest.displayName) case final name?) {
        byName.putIfAbsent(name.toLowerCase(), () => []).add(guest);
      }
    }
    take(byName.values);
    found.sort((a, b) => b.length.compareTo(a.length));
    return [
      for (final set in found)
        HostProgramHouseholdSuggestion(
          guests: set,
          lastName:
              {
                    for (final guest in set)
                      _lastName(guest.displayName)?.toLowerCase(),
                  }.length ==
                  1
              ? _lastName(set.first.displayName)
              : null,
        ),
    ];
  }

  /// Guests who belong to no household, by name.
  List<ProgramGuestRow> get unaffiliated {
    final page = guests;
    if (page == null) return const [];
    final housed = {
      for (final household in page.households) ...household.memberGuestIds,
    };
    return [
      for (final guest in page.guests)
        if (guest.householdId == null && !housed.contains(guest.guestId)) guest,
    ]..sort((a, b) => a.displayName.compareTo(b.displayName));
  }

  HostProgramHousehold? household(String householdId) =>
      households.where((h) => h.id == householdId).firstOrNull;

  /// Households with at least one invited member still to answer.
  int get waitingHouseholds => households.where((h) => !h.replied).length;

  /// Everyone who still owes an answer, when some of them are in no household
  /// and counting households would leave them out.
  int? get waitingGuests {
    final waiting = filteredPeople(HostProgramGuestFilter.noReply);
    return waiting.any((person) => person.household == null)
        ? waiting.length
        : null;
  }

  List<HostProgramHousehold> filtered(HostProgramGuestFilter filter) =>
      switch (filter) {
        HostProgramGuestFilter.all => households,
        HostProgramGuestFilter.noReply =>
          households.where((h) => !h.replied).toList(),
      };

  /// Days from [now] to the first function, or to the program start.
  int? daysToGo(DateTime now) {
    final start = program?.startsAt;
    if (start == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    final first = DateTime(start.year, start.month, start.day);
    return first.difference(today).inDays;
  }
}

/// The last word of a name of two words or more, unless it is an initial.
String? _lastName(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  final last = words.last.replaceAll('.', '');
  return words.length < 2 || last.length < 2 ? null : last;
}

int _groupRank(ProgramGuestGroupRow group) =>
    (group.dimension == 'side' ? 0 : 1) * 1000 + (group.sortOrder ?? 999);

/// The last day a date field of a program offers.
DateTime programLastPickableDay(DateTime today) => DateTime(today.year + 10);

/// The day it is at [instant] in [timezone], as the plain date a date field
/// takes. A zoned date compares by instant, and the phone's own midnight is
/// another one.
DateTime programLocalDay(DateTime instant, String timezone) {
  final local = programCalendarDateAtInstant(instant, timezone);
  return DateTime(local.year, local.month, local.day);
}
