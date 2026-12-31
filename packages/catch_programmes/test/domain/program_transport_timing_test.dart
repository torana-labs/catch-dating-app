import 'package:catch_programmes/domain/program_calendar.dart';
import 'package:catch_programmes/domain/program_transport_timing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const settings = <String, Object?>{
    'bandWindowMillis': 1800000,
    'maxReadyWaitMillis': 600000,
    'domesticExitLagMillis': 1500000,
    'internationalExitLagMillis': 3600000,
    'vehicleClasses': ['sedan'],
  };

  test('timing reads in minutes and leaves the vehicles alone', () {
    final timing = ProgramTransportTiming.tryParse(settings)!;
    expect(timing.domesticExit, 25);
    expect(timing.internationalExit, 60);
    expect(timing.readyWait, 10);
    expect(timing.groupWindow, 30);
    expect(timing.applyTo(settings), settings);
    expect(timing.copyWith(readyWait: 15).applyTo(settings), {
      ...settings,
      'maxReadyWaitMillis': 900000,
    });
    expect(ProgramTransportTiming.tryParse(null), isNull);
    expect(ProgramTransportTiming.tryParse(const {}), isNull);
  });

  test('a one-day program ends after it starts, on the same day', () {
    final day = DateTime(2026, 12, 12);
    final start = programCalendarDateInstant(day, 'Asia/Kolkata');
    final end = programLastDayEnd(day, 'Asia/Kolkata');
    expect(end.isAfter(start), isTrue);
    expect(end.toUtc(), DateTime.utc(2026, 12, 12, 18, 29));
    expect(programCalendarDateAtInstant(end, 'Asia/Kolkata').day, 12);
    // The day the clocks go back has 25 hours.
    expect(
      programLastDayEnd(DateTime(2026, 11), 'America/New_York').toUtc(),
      DateTime.utc(2026, 11, 2, 4, 59),
    );
  });
}
