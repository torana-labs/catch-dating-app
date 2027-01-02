import 'package:catch_host_app/live/widgets/host_day_time_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final evening = DateTime(2027, 3, 5, 19, 30);
  late List<int?> picked;

  setUp(() => picked = []);

  Future<void> pump(
    WidgetTester tester, {
    required DateTime until,
    DateTime? at,
    DateTime? from,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: Scaffold(
          body: HostDayTimeField.running(
            label: 'Answer by',
            optional: true,
            at: at?.millisecondsSinceEpoch,
            from: (from ?? evening).millisecondsSinceEpoch,
            until: until.millisecondsSinceEpoch,
            opensOn: until.millisecondsSinceEpoch,
            onChanged: picked.add,
          ),
        ),
      ),
    ),
  );

  testWidgets('one evening asks for the time alone', (tester) async {
    await pump(tester, until: DateTime(2027, 3, 5, 23));
    expect(find.byType(CatchDateField), findsNothing);
    tester.widget<CatchTimeField>(find.byType(CatchTimeField)).onChanged!(
      const TimeOfDay(hour: 21, minute: 15),
    );
    expect(picked, [DateTime(2027, 3, 5, 21, 15).millisecondsSinceEpoch]);
  });

  testWidgets('a night past midnight asks for the day, then the time', (
    tester,
  ) async {
    final until = DateTime(2027, 3, 6, 1);
    await pump(tester, until: until);
    expect(find.byType(CatchTimeField), findsNothing);
    final day = tester.widget<CatchDateField>(find.byType(CatchDateField));
    // The time it starts from is 1 a.m., which the first day no longer has.
    day.onChanged!(DateTime(2027, 3, 5));
    day.onChanged!(DateTime(2027, 3, 6));
    day.onChanged!(null);
    expect(picked, [
      evening.millisecondsSinceEpoch,
      until.millisecondsSinceEpoch,
      null,
    ]);

    picked.clear();
    await pump(tester, until: until, at: evening);
    tester.widget<CatchTimeField>(find.byType(CatchTimeField)).onChanged!(
      const TimeOfDay(hour: 22, minute: 0),
    );
    expect(picked, [DateTime(2027, 3, 5, 22).millisecondsSinceEpoch]);
  });

  testWidgets('an event that is over locks it', (tester) async {
    await pump(tester, until: evening, from: evening);
    expect(
      tester.widget<CatchTimeField>(find.byType(CatchTimeField)).onChanged,
      isNull,
    );
  });
}
