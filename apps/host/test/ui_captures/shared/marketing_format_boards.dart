// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.
//
// The format boards for the kinds of night the website's organizer pages
// speak to: a trek's groups on the way down, a team social's mixed groups,
// and the answers that shape a supper's tables and a quiz's teams.

import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/formats/formats_mix_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_screen.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/formats/formats_rules_controller.dart';
import 'package:catch_host_app/live/formats/formats_rules_screen.dart';
import 'package:catch_host_app/live/formats/formats_run_controller.dart';
import 'package:catch_host_app/live/formats/formats_run_screen.dart';
import 'package:catch_host_app/live/formats/formats_run_state.dart';
import 'package:catch_host_app/live/formats/formats_sweep_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/domain/event_success_assignment_features.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter/widgets.dart';

import '../../support/live/formats_captures.dart';

Event _event(
  String id,
  String name,
  ActivityKind kind,
  DateTime start, {
  required int booked,
  Duration length = const Duration(hours: 3),
}) => buildEvent(
  id: id,
  organizerId: HostOperationsFixtures.primaryOrganizer.id,
  name: name,
  startTime: start,
  endTime: start.add(length),
  capacityLimit: booked,
  bookedCount: booked,
  checkedInCount: booked,
  eventFormat: EventFormatSnapshot.fromActivityKind(kind),
);

// ---- A trek on the way down ----------------------------------------------

final _trek = _event(
  'marketing-back-trek',
  'Sunday Sunrise Trek',
  ActivityKind.walking,
  DateTime(2026, 10, 25, 5, 30),
  booked: 26,
  length: const Duration(hours: 4),
);

EventAttendee _walker(int index, String name) => EventAttendee(
  id: 'trek-$index',
  eventId: _trek.id,
  organizerId: _trek.organizerId,
  displayName: name,
  searchName: name.toLowerCase(),
  source: EventAttendeeSource.hostImport,
  status: EventAttendeeStatus.checkedIn,
  checkedInAt: _trek.startTime,
  phoneE164: '+91980000000$index',
  createdAt: _trek.startTime,
  updatedAt: _trek.startTime,
);

/// Two groups down, two people of the third still on the trail.
final _trekBack = HostFormatsRunState(
  status: HostFormatsRunStatus.running,
  stepTitle: 'Walk down together',
  stepIndex: 4,
  stepCount: 5,
  pods: const [
    HostFormatsRunPod(id: 'ridge', label: 'Ridge', back: 9, total: 9),
    HostFormatsRunPod(id: 'forest', label: 'Forest', back: 10, total: 10),
    HostFormatsRunPod(id: 'summit', label: 'Summit', back: 5, total: 7),
  ],
  sweep: HostFormatsSweepState(
    status: HostFormatsSweepStatus.ready,
    checkedIn: 26,
    out: [
      HostFormatsOut(attendee: _walker(1, 'Ira Kapoor'), group: 'Summit'),
      HostFormatsOut(attendee: _walker(2, 'Sid Rao'), group: 'Summit'),
    ],
  ),
);

List<Object> marketingTrekBackOverrides() => [
  hostFormatsRunControllerProvider(_trek).overrideWithValue(_trekBack),
  hostSteppingCapture(_trek, step: 4),
];

Widget marketingTrekBackCapture() => HostFormatsRunScreen(
  organizer: HostOperationsFixtures.primaryOrganizer,
  event: _trek,
  now: DateTime(2026, 10, 25, 9, 12),
);

// ---- A team social mixing its groups -------------------------------------

final _teamSocial = _event(
  'marketing-mix-teams',
  'Friday Team Social',
  ActivityKind.openActivity,
  DateTime(2026, 10, 23, 18),
  booked: 24,
);

/// Six people to a group, none of them with their own team.
final _teamMix = HostFormatsMixState(
  status: HostFormatsMixStatus.running,
  plan: EventSuccessPlan.defaultForEvent(
    _teamSocial,
    now: _teamSocial.startTime,
  ).copyWith(status: EventSuccessPlanStatus.live, activeStepIndex: 3),
  stepIndex: 3,
  steps: 5,
  stepStartsAt: DateTime(2026, 10, 23, 19, 10),
  tables: const [
    HostFormatsTable(
      label: 'Group 1',
      people: ['Aanya', 'Dev', 'Ira', 'Sam', 'Rhea', 'Tara'],
    ),
    HostFormatsTable(
      label: 'Group 2',
      people: ['Kabir', 'Neel', 'Ishaan', 'Meera', 'Zoya', 'Arjun'],
    ),
    HostFormatsTable(
      label: 'Group 3',
      people: ['Sana', 'Priya', 'Vikram', 'Rohan', 'Leela', 'Omar'],
    ),
    HostFormatsTable(
      label: 'Group 4',
      people: ['Maya', 'Karan', 'Diya', 'Farhan', 'Nisha', 'Aditya'],
    ),
  ],
);

List<Object> marketingTeamMixOverrides() => [
  hostFormatsMixControllerProvider(_teamSocial).overrideWithValue(_teamMix),
];

Widget marketingTeamMixCapture() => HostFormatsMixScreen(
  event: _teamSocial,
  now: DateTime(2026, 10, 23, 19, 8),
);

// ---- The answers that shape the groups -----------------------------------

/// One booking question that shapes the groups: its choices, whether people
/// who answer alike sit together, and how many agreed to its use.
typedef _RuleStory = ({
  String id,
  String label,
  List<String> options,
  String mode,
  double weight,
  int agreed,
});

EventSuccessAssignmentFeaturePreview _preview(
  Event event,
  List<_RuleStory> stories,
) {
  final source = EventSuccessAssignmentFeatureSource.fromJson({
    'formId': 'booking',
    'formTitle': 'Booking form',
    'versionId': 'v1',
    'isActiveVersion': true,
    'questions': [
      for (final story in stories)
        {
          'questionId': story.id,
          'label': story.label,
          'kind': 'singleChoice',
          'options': [
            for (final (index, option) in story.options.indexed)
              {'optionId': '${story.id}-$index', 'label': option},
          ],
        },
    ],
  });
  final rules = [
    for (final (index, story) in stories.indexed)
      EventSuccessAssignmentFeatureRule.fromPublishedQuestion(
        source: source,
        question: source.questions[index],
        kind: 'category',
        mode: story.mode,
        weight: story.weight,
      ),
  ];
  return EventSuccessAssignmentFeaturePreview(
    eventId: event.id,
    revision: 4,
    rosterCount: event.capacityLimit,
    sources: [source],
    savedRules: rules,
    coverage: [
      for (final (index, story) in stories.indexed)
        EventSuccessAssignmentFeatureCoverage(
          featureId: rules[index].featureId,
          grantedCount: story.agreed,
          usableCount: story.agreed,
          missingCount: event.capacityLimit - story.agreed,
        ),
    ],
  );
}

final marketingSupperRulesEvent = _event(
  'marketing-rules-supper',
  'Long Table Supper',
  ActivityKind.dinner,
  DateTime(2026, 11, 4, 20),
  booked: 14,
);

final marketingQuizRulesEvent = _event(
  'marketing-rules-quiz',
  'Tuesday Trivia Night',
  ActivityKind.pubQuiz,
  DateTime(2026, 11, 3, 19, 30),
  booked: 40,
);

final marketingTeamRulesEvent = _event(
  'marketing-rules-teams',
  'Friday Team Social',
  ActivityKind.openActivity,
  DateTime(2026, 10, 23, 18),
  booked: 72,
);

const _teamStories = <_RuleStory>[
  (
    id: 'team',
    label: 'Which team are you on?',
    options: ['Design', 'Engineering', 'Sales', 'Support'],
    mode: 'preferDifferent',
    weight: 3,
    agreed: 70,
  ),
  (
    id: 'joined',
    label: 'How long have you been here?',
    options: ['Under six months', 'Up to two years', 'Longer'],
    mode: 'balanceAcrossGroups',
    weight: 2,
    agreed: 68,
  ),
];

const _supperStories = <_RuleStory>[
  (
    id: 'first',
    label: 'Is this your first supper with us?',
    options: ['Yes', 'No'],
    mode: 'balanceAcrossGroups',
    weight: 3,
    agreed: 13,
  ),
  (
    id: 'talk',
    label: 'What could you talk about all night?',
    options: ['Food', 'Books', 'Travel', 'Work'],
    mode: 'preferDifferent',
    weight: 2,
    agreed: 12,
  ),
];

const _quizStories = <_RuleStory>[
  (
    id: 'round',
    label: 'Which round are you best at?',
    options: ['Music', 'Film', 'Sport', 'History'],
    mode: 'balanceAcrossGroups',
    weight: 3,
    agreed: 36,
  ),
  (
    id: 'first',
    label: 'Is this your first quiz with us?',
    options: ['Yes', 'No'],
    mode: 'balanceAcrossGroups',
    weight: 2,
    agreed: 38,
  ),
];

List<Object> marketingRulesOverrides() => [
  for (final (event, stories) in [
    (marketingSupperRulesEvent, _supperStories),
    (marketingQuizRulesEvent, _quizStories),
    (marketingTeamRulesEvent, _teamStories),
  ])
    hostFormatsRulesControllerProvider(
      event,
    ).overrideWithValue(hostFormatsRulesState(_preview(event, stories))),
];

Widget marketingRulesCapture(Event event) =>
    HostFormatsRulesScreen(event: event);
