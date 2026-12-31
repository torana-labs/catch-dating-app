import 'package:meta/meta.dart';

/// How long guests take at the airport and how their cars are grouped, in
/// minutes: the timing part of a program's `transportSettings`.
@immutable
class ProgramTransportTiming {
  const ProgramTransportTiming({
    required this.domesticExit,
    required this.internationalExit,
    required this.readyWait,
    required this.groupWindow,
  });

  /// Null when [settings] is missing or lacks a timing.
  static ProgramTransportTiming? tryParse(Map<String, Object?>? settings) =>
      switch (settings) {
        {
          'domesticExitLagMillis': final num domestic,
          'internationalExitLagMillis': final num international,
          'maxReadyWaitMillis': final num wait,
          'bandWindowMillis': final num window,
        } =>
          ProgramTransportTiming(
            domesticExit: _minutes(domestic),
            internationalExit: _minutes(international),
            readyWait: _minutes(wait),
            groupWindow: _minutes(window),
          ),
        _ => null,
      };

  /// From landing to the curb.
  final int domesticExit;
  final int internationalExit;

  /// The longest a guest who is ready waits before the group is overdue.
  final int readyWait;

  /// Guests at the curb within this long of each other are offered one car.
  final int groupWindow;

  ProgramTransportTiming copyWith({
    int? domesticExit,
    int? internationalExit,
    int? readyWait,
    int? groupWindow,
  }) => ProgramTransportTiming(
    domesticExit: domesticExit ?? this.domesticExit,
    internationalExit: internationalExit ?? this.internationalExit,
    readyWait: readyWait ?? this.readyWait,
    groupWindow: groupWindow ?? this.groupWindow,
  );

  /// [settings] with these timings; the vehicles stay as they are.
  Map<String, Object?> applyTo(Map<String, Object?> settings) => {
    ...settings,
    'domesticExitLagMillis': domesticExit * _minute,
    'internationalExitLagMillis': internationalExit * _minute,
    'maxReadyWaitMillis': readyWait * _minute,
    'bandWindowMillis': groupWindow * _minute,
  };

  static const _minute = Duration.millisecondsPerMinute;

  static int _minutes(num millis) => (millis / _minute).round();

  @override
  bool operator ==(Object other) =>
      other is ProgramTransportTiming &&
      other.domesticExit == domesticExit &&
      other.internationalExit == internationalExit &&
      other.readyWait == readyWait &&
      other.groupWindow == groupWindow;

  @override
  int get hashCode =>
      Object.hash(domesticExit, internationalExit, readyWait, groupWindow);
}
