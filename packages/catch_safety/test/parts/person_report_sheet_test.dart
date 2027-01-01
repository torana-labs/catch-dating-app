import 'dart:async';

import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = AppLocalizationsEn();

void main() {
  testWidgets('a picked reason goes out only with the button', (tester) async {
    final sent = <PersonReportReason>[];
    final opened = await _open(tester, (reason) async => sent.add(reason));

    await tester.tap(find.byKey(PersonReportSheet.sendKey));
    await tester.pump();
    expect(sent, isEmpty, reason: 'nothing is picked yet');

    await tester.tap(find.text(_l10n.personReportHarassment));
    await tester.pump();
    await tester.tap(find.text(_l10n.personReportStalking));
    await tester.pump();
    expect(sent, isEmpty);

    await tester.tap(find.byKey(PersonReportSheet.sendKey));
    await pumpFeatureUi(tester);
    expect(sent, [PersonReportReason.stalking]);
    expect(find.byType(PersonReportSheet), findsNothing);
    expect(await opened.result, isTrue);
  });

  testWidgets('it offers every reason, what threatens safety first', (
    tester,
  ) async {
    await _open(tester, (_) async {});
    final rows = [
      for (final row in tester.widgetList<CatchMenuRow<PersonReportReason>>(
        find.byType(CatchMenuRow<PersonReportReason>),
      ))
        row.item.value,
    ];
    expect(rows, unorderedEquals(PersonReportReason.values));
    final urgent = rows.takeWhile((reason) => reason.threatensSafety).length;
    expect(
      rows.skip(urgent).where((reason) => reason.threatensSafety),
      isEmpty,
    );
  });

  testWidgets('while it sends, a second tap sends nothing more', (
    tester,
  ) async {
    final answer = Completer<void>();
    var sends = 0;
    final opened = await _open(tester, (_) {
      sends++;
      return answer.future;
    });
    await tester.tap(find.text(_l10n.personReportFraud));
    await tester.pump();
    final send = tester.getCenter(find.byKey(PersonReportSheet.sendKey));
    await tester.tapAt(send);
    await tester.pump();
    await tester.tapAt(send);
    await tester.pump();
    expect(sends, 1);

    answer.complete();
    await pumpFeatureUi(tester);
    expect(await opened.result, isTrue);
  });

  testWidgets('a failure stays in the sheet, and the same reason goes again', (
    tester,
  ) async {
    final sent = <PersonReportReason>[];
    final opened = await _open(tester, (reason) async {
      sent.add(reason);
      if (sent.length == 1) throw StateError('no answer');
    });
    await tester.tap(find.text(_l10n.personReportThreats));
    await tester.pump();
    await tester.tap(find.byKey(PersonReportSheet.sendKey));
    await pumpFeatureUi(tester);
    expect(find.byType(PersonReportSheet), findsOneWidget);
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);

    await tester.tap(find.byKey(PersonReportSheet.sendKey));
    await pumpFeatureUi(tester);
    expect(sent, [PersonReportReason.threats, PersonReportReason.threats]);
    expect(await opened.result, isTrue);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('it fits a small phone at text size $scale', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, (_) async {});
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(PersonReportSheet.sendKey).hitTestable(),
        findsOneWidget,
      );
    });
  }
}

/// What the sheet said when it closed.
class _Opened {
  Future<bool>? result;
}

Future<_Opened> _open(
  WidgetTester tester,
  Future<void> Function(PersonReportReason reason) onSend,
) async {
  if (tester.view.physicalSize.width > 400) {
    tester.view.physicalSize = const Size(390, 1200);
  }
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = _Opened();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => opened.result = showPersonReportSheet(
              context,
              name: 'Taylor',
              onSend: onSend,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await pumpFeatureUi(tester);
  return opened;
}
