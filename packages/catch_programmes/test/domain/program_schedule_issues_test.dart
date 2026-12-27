import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_schedule_issues.dart';
import 'package:flutter_test/flutter_test.dart';

// 12 to 14 December 2026 in India, five and a half hours ahead of UTC.
DateTime _ist(int day, int hour, [int minute = 0]) => DateTime.utc(
  2026,
  12,
  day,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

OrganizerProgramSettings _program([ProgramKind kind = ProgramKind.wedding]) =>
    OrganizerProgramSettings(
      programId: 'program',
      organizerId: 'organizer',
      kind: kind,
      title: 'Aditi and Kabir’s wedding',
      timezone: 'Asia/Kolkata',
      status: ProgramStatus.active,
      startsAt: _ist(12, 0),
      endsAt: _ist(14, 0),
      capabilities: const [],
      revision: 1,
    );

OrganizerFunctionDetail _function(
  String name,
  DateTime startsAt,
  DateTime endsAt, {
  String venue = 'Courtyard',
  ProgramFunctionStatus status = ProgramFunctionStatus.scheduled,
  String? dressCode,
}) => OrganizerFunctionDetail(
  functionId: name.toLowerCase(),
  name: name,
  startsAt: startsAt,
  endsAt: endsAt,
  venueName: venue,
  status: status,
  invitationMode: 'everyone',
  checkInEnabled: true,
  revision: 1,
  dressCode: dressCode,
);

ProgramPlannedMessage _planned(
  ProgramMessageTemplate template, [
  String? functionId,
]) => ProgramPlannedMessage(
  momentId: '${template.name}-$functionId',
  name: template.name,
  revision: 1,
  anchorKind: functionId == null
      ? ProgramMessageAnchorKind.date
      : ProgramMessageAnchorKind.function,
  anchorId: functionId,
  state: ProgramMessageState.planned,
  sentCount: 0,
  nextRunAt: null,
  scheduledAt: null,
  offsetMinutes: null,
  audience: null,
  audienceFunctionId: null,
  template: template,
);

void main() {
  group('schedule issues', () {
    final haldi = _function('Haldi', _ist(12, 10), _ist(12, 13));

    test('functions that overlap say by how long', () {
      final issue = programScheduleIssues(_program(), [
        _function('Sangeet', _ist(12, 12, 15), _ist(12, 16)),
        haldi,
      ]).single;
      expect(issue, isA<ProgramScheduleOverlap>());
      issue as ProgramScheduleOverlap;
      expect(issue.first.name, 'Haldi');
      expect(issue.opens.name, 'Sangeet');
      expect(issue.overlap, const Duration(minutes: 45));
    });

    test('a short gap matters only between venues', () {
      List<ProgramScheduleIssue> next(String venue) =>
          programScheduleIssues(_program(), [
            haldi,
            _function('Lunch', _ist(12, 13, 10), _ist(12, 15), venue: venue),
          ]);
      expect(next('courtyard '), isEmpty);
      expect(
        (next('Lake house').single as ProgramScheduleTight).gap,
        const Duration(minutes: 10),
      );
    });

    test('a party past midnight on the last day is inside the program', () {
      final issues = programScheduleIssues(_program(), [
        _function('Welcome', _ist(11, 19), _ist(11, 22)),
        _function('Reception', _ist(14, 20), _ist(15, 1)),
        _function('Brunch', _ist(15, 10), _ist(15, 12)),
      ]);
      expect(
        [for (final issue in issues) issue.opens.name],
        ['Welcome', 'Brunch'],
      );
    });

    test('canceled functions and side by side sessions are fine', () {
      final sangeet = _function('Sangeet', _ist(12, 12), _ist(12, 16));
      expect(
        programScheduleIssues(_program(ProgramKind.corporate), [
          haldi,
          sangeet,
        ]),
        isEmpty,
      );
      expect(
        programScheduleIssues(_program(), [
          haldi,
          _function(
            'Mehendi',
            _ist(12, 12),
            _ist(12, 16),
            status: ProgramFunctionStatus.cancelled,
          ),
        ]),
        isEmpty,
      );
    });
  });

  group('ready-made messages', () {
    final functions = [
      _function(
        'Sangeet',
        _ist(13, 19),
        _ist(13, 23),
        dressCode: 'Indo-western',
      ),
      _function('Haldi', _ist(12, 10), _ist(12, 13)),
    ];
    List<String> ready(
      List<ProgramPlannedMessage> messages, {
      DateTime? now,
      List<OrganizerFunctionDetail>? of,
    }) => [
      for (final message in programReadyMessages(
        ProgramPlannedMessages(messages: messages),
        of ?? functions,
        now ?? _ist(1, 9),
      ))
        '${message.template.name} ${message.function?.name}',
    ];

    test('fill what each coming function lacks', () {
      expect(ready([]), [
        'rsvpReminder null',
        'functionStarting Haldi',
        'getReady Sangeet',
        'functionStarting Sangeet',
      ]);
      expect(
        ready([
          _planned(ProgramMessageTemplate.rsvpReminder),
          _planned(ProgramMessageTemplate.functionStarting, 'sangeet'),
        ]),
        ['functionStarting Haldi', 'getReady Sangeet'],
      );
    });

    test('stop once functions have started, and never flood the page', () {
      expect(ready([], now: _ist(12, 11)), isNot(contains('Haldi')));
      expect(ready([], now: _ist(20, 0)), isEmpty);
      expect(
        ready(
          [],
          of: [
            for (var i = 0; i < 10; i++)
              _function('Session $i', _ist(12, 8 + i), _ist(12, 9 + i)),
          ],
        ),
        hasLength(programReadyMessageLimit),
      );
    });
  });
}
