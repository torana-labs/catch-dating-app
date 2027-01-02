import 'package:catch_ui/catch_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/french_words.dart';
import '../support/pump_helpers.dart';

final _date = frenchWords.datePicker;

void main() {
  testWidgets('the date picker says the scope\'s words and clamps its date', (
    tester,
  ) async {
    DateTime? selected;
    await tester.pumpWidget(
      _wrap((context) async {
        selected = await showCatchDatePicker(
          context: context,
          initialDate: DateTime(2025),
          firstDate: DateTime(2026, 5, 1, 12),
          lastDate: DateTime(2026, 5, 31, 23),
        );
      }),
    );
    await tester.tap(find.text('Open'));
    await pumpUi(tester);
    expect(find.text(_date.title), findsOneWidget);
    expect(find.text(_date.cancelLabel), findsOneWidget);
    expect(find.text('Done'), findsNothing);
    final picker = tester.widget<CupertinoDatePicker>(
      find.byType(CupertinoDatePicker),
    );
    expect(picker.initialDateTime, DateTime(2026, 5));
    expect(picker.minimumDate, DateTime(2026, 5));
    expect(picker.maximumDate, DateTime(2026, 5, 31));
    await tester.tap(find.text(_date.doneLabel));
    await pumpUi(tester);
    expect(selected, DateTime(2026, 5));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'shared time picker cancels without committing its initial time',
    (tester) async {
      TimeOfDay? selected = const TimeOfDay(hour: 12, minute: 30);
      await tester.pumpWidget(
        _wrap((context) async {
          selected = await showCatchTimePicker(
            context: context,
            title: 'Heure du départ',
            initialTime: const TimeOfDay(hour: 7, minute: 30),
          );
        }),
      );
      await tester.tap(find.text('Open'));
      await pumpUi(tester);
      expect(find.text('Heure du départ'), findsOneWidget);
      expect(find.text(frenchWords.timePicker.title), findsNothing);
      await tester.tap(find.text(_date.cancelLabel));
      await pumpUi(tester);
      expect(selected, isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('Material date selection retains the framework picker', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap((context) async {
        await showCatchDatePicker(
          context: context,
          initialDate: DateTime(2026, 5, 12),
          firstDate: DateTime(2026, 5),
          lastDate: DateTime(2026, 5, 31),
        );
      }),
    );
    await tester.tap(find.text('Open'));
    await pumpUi(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.byType(CatchWheelPickerSheet), findsNothing);
    expect(find.text(_date.title), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a question says the scope\'s answer, or its page\'s own', (
    tester,
  ) async {
    bool? selected;
    await tester.pumpWidget(
      _wrap((context) async {
        selected = await showCatchConfirmDialog(
          context: context,
          title: 'Supprimer le brouillon ?',
          confirmLabel: 'Supprimer',
          danger: true,
        );
      }),
    );
    await tester.tap(find.text('Open'));
    await pumpUi(tester);
    expect(find.text('Annuler'), findsOneWidget);
    expect(find.text('Confirmer'), findsNothing);
    expect(
      tester
          .widget<CatchButton>(find.widgetWithText(CatchButton, 'Supprimer'))
          .variant,
      CatchButtonVariant.danger,
    );
    await tester.tap(find.text('Supprimer'));
    await pumpUi(tester);
    expect(selected, isTrue);
  });
}

Widget _wrap(Future<void> Function(BuildContext) onOpen) => MaterialApp(
  theme: CatchTheme.light,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, app) => CatchCopyScope(copy: frenchWords, child: app!),
  home: Scaffold(
    body: Builder(
      builder: (context) =>
          CatchButton(label: 'Open', onPressed: () => onOpen(context)),
    ),
  ),
);
