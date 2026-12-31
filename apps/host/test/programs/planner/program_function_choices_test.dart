import 'package:catch_host_app/programs/planner/program_function_choices.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter_test/flutter_test.dart';

OrganizerProgramSettings _wedding(int days) => OrganizerProgramSettings(
  programId: 'wedding',
  organizerId: 'organizer',
  kind: ProgramKind.wedding,
  title: 'A wedding',
  timezone: 'Asia/Kolkata',
  status: ProgramStatus.active,
  startsAt: DateTime(2026, 12, 30),
  endsAt: DateTime(2026, 12, 30 + days - 1, 23),
  capabilities: const [],
  revision: 1,
);

void main() {
  for (final days in [1, 2, 3, 4, 6]) {
    test('a $days-day wedding fits its functions without overlaps', () {
      final program = _wedding(days);
      final schedule = hostWeddingStarterSchedule(program);
      expect(schedule, hasLength(days == 1 ? 3 : 5));
      expect({
        for (final function in schedule) function.choice,
      }, hasLength(schedule.length));
      for (var i = 0; i < schedule.length; i++) {
        final function = schedule[i];
        expect(function.endsAt.isAfter(function.startsAt), isTrue);
        expect(function.startsAt.isBefore(program.startsAt), isFalse);
        expect(function.endsAt.isAfter(program.endsAt), isFalse);
        if (i > 0) {
          expect(
            function.startsAt.isBefore(schedule[i - 1].endsAt),
            isFalse,
            reason: '${function.choice} starts before the last one ends',
          );
        }
      }
    });
  }

  test('every kind of program offers its own names, then something else', () {
    for (final kind in ProgramKind.values) {
      final choices = HostProgramFunctionChoice.of(kind);
      expect(choices.last, HostProgramFunctionChoice.other);
      expect(choices.toSet(), hasLength(choices.length));
    }
    expect(
      HostProgramFunctionChoice.of(ProgramKind.corporate),
      isNot(contains(HostProgramFunctionChoice.haldi)),
    );
  });
}
