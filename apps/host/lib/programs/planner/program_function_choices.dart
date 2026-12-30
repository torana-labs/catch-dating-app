import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';

/// A name the function sheet offers ready-made, with the time of day it
/// usually has. [other] is a name the planner types.
enum HostProgramFunctionChoice {
  mehndi(startHour: 11, hours: 3),
  haldi(startHour: 10, hours: 2),
  sangeet(startHour: 19, hours: 4),
  ceremony(startHour: 18, hours: 4),
  reception(startHour: 19, hours: 4),
  engagement(startHour: 18, hours: 3),
  cocktails(startHour: 19, hours: 3),
  welcomeDinner(startHour: 19, hours: 3),
  afterParty(startHour: 22, hours: 3),
  farewellBrunch(startHour: 11, hours: 3),
  openingSession(startHour: 10, hours: 1),
  workshop(startHour: 11, hours: 2),
  teamActivity(startHour: 15, hours: 3),
  dinner(startHour: 19, hours: 3),
  closingSession(startHour: 16, hours: 1),
  other(startHour: 18, hours: 4);

  const HostProgramFunctionChoice({
    required this.startHour,
    required this.hours,
  });

  final int startHour;
  final int hours;

  /// The names offered for a [kind] of program, [other] last.
  static List<HostProgramFunctionChoice> of(ProgramKind kind) => switch (kind) {
    ProgramKind.wedding => const [
      mehndi,
      haldi,
      sangeet,
      ceremony,
      reception,
      engagement,
      cocktails,
      welcomeDinner,
      afterParty,
      farewellBrunch,
      other,
    ],
    ProgramKind.corporate => const [
      openingSession,
      workshop,
      teamActivity,
      welcomeDinner,
      dinner,
      afterParty,
      closingSession,
      other,
    ],
    ProgramKind.social || ProgramKind.other => const [
      welcomeDinner,
      cocktails,
      dinner,
      afterParty,
      farewellBrunch,
      other,
    ],
  };

  String label(AppLocalizations l10n) => switch (this) {
    mehndi => l10n.hostProgramFunctionChoiceMehndi,
    haldi => l10n.hostProgramFunctionChoiceHaldi,
    sangeet => l10n.hostProgramFunctionChoiceSangeet,
    ceremony => l10n.hostProgramFunctionChoiceCeremony,
    reception => l10n.hostProgramFunctionChoiceReception,
    engagement => l10n.hostProgramFunctionChoiceEngagement,
    cocktails => l10n.hostProgramFunctionChoiceCocktails,
    welcomeDinner => l10n.hostProgramFunctionChoiceWelcomeDinner,
    afterParty => l10n.hostProgramFunctionChoiceAfterParty,
    farewellBrunch => l10n.hostProgramFunctionChoiceFarewellBrunch,
    openingSession => l10n.hostProgramFunctionChoiceOpeningSession,
    workshop => l10n.hostProgramFunctionChoiceWorkshop,
    teamActivity => l10n.hostProgramFunctionChoiceTeamActivity,
    dinner => l10n.hostProgramFunctionChoiceDinner,
    closingSession => l10n.hostProgramFunctionChoiceClosingSession,
    other => l10n.hostProgramFunctionChoiceOther,
  };

  /// What guests usually wear, for the functions a starter schedule adds.
  String? dressCode(AppLocalizations l10n) => switch (this) {
    mehndi => l10n.hostProgramFunctionWearMehndi,
    haldi => l10n.hostProgramFunctionWearHaldi,
    sangeet => l10n.hostProgramFunctionWearSangeet,
    ceremony => l10n.hostProgramFunctionWearCeremony,
    reception => l10n.hostProgramFunctionWearReception,
    _ => null,
  };
}

/// The program's days, first to last.
List<DateTime> hostProgramDays(OrganizerProgramSettings program) {
  final last = DateTime(
    program.endsAt.year,
    program.endsAt.month,
    program.endsAt.day,
  );
  final start = program.startsAt;
  return [
    for (
      var day = DateTime(start.year, start.month, start.day);
      !day.isAfter(last);
      day = DateTime(day.year, day.month, day.day + 1)
    )
      day,
  ];
}

/// One function of a starter schedule.
typedef HostProgramStarterFunction = ({
  HostProgramFunctionChoice choice,
  DateTime startsAt,
  DateTime endsAt,
});

/// A usual wedding, fitted to the program's days so that no two functions
/// overlap. A one-day wedding leaves out the Mehndi and the Sangeet.
List<HostProgramStarterFunction> hostWeddingStarterSchedule(
  OrganizerProgramSettings program,
) {
  const mehndi = HostProgramFunctionChoice.mehndi;
  const haldi = HostProgramFunctionChoice.haldi;
  const sangeet = HostProgramFunctionChoice.sangeet;
  const ceremony = HostProgramFunctionChoice.ceremony;
  const reception = HostProgramFunctionChoice.reception;
  final days = hostProgramDays(program);
  final plan = switch (days.length) {
    0 => const <(HostProgramFunctionChoice, int, int)>[],
    1 => const [(haldi, 0, 9), (ceremony, 0, 12), (reception, 0, 19)],
    2 => const [
      (haldi, 0, 10),
      (mehndi, 0, 14),
      (sangeet, 0, 19),
      (ceremony, 1, 11),
      (reception, 1, 19),
    ],
    3 => const [
      (mehndi, 0, 11),
      (sangeet, 0, 19),
      (haldi, 1, 10),
      (ceremony, 1, 18),
      (reception, 2, 19),
    ],
    _ => const [
      (mehndi, 0, 11),
      (haldi, 1, 10),
      (sangeet, 1, 19),
      (ceremony, 2, 18),
      (reception, 3, 19),
    ],
  };
  return [
    for (final (choice, index, hour) in plan)
      (
        choice: choice,
        startsAt: DateTime(
          days[index].year,
          days[index].month,
          days[index].day,
          hour,
        ),
        endsAt: DateTime(
          days[index].year,
          days[index].month,
          days[index].day,
          hour + choice.hours,
        ),
      ),
  ];
}
