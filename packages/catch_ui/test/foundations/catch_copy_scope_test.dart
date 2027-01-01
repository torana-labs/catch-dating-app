import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';
import '../support/tooltip_finder.dart';

String _clear(String label) => 'Effacer $label';
String _count(int count) => 'Filtrer, $count';

final _french = CatchCopy(
  field: CatchCopy.english.field.copyWith(doneLabel: 'Terminé'),
  search: const CatchSearchFieldCopy(
    searchLabel: 'Rechercher',
    clearTooltip: _clear,
    closeSearchLabel: 'Fermer la recherche',
    filterLabel: 'Filtrer',
    filterCountLabel: _count,
  ),
  datePicker: const CatchPickerCopy(
    title: 'Choisir une date',
    cancelLabel: 'Annuler',
    doneLabel: 'OK',
  ),
  timePicker: CatchCopy.english.timePicker,
  fewer: CatchCopy.english.fewer,
  more: CatchCopy.english.more,
  noMatches: CatchCopy.english.noMatches,
  date: CatchCopy.english.date,
  duration: CatchCopy.english.duration,
  noName: 'Sans nom',
  chooseOne: 'Choisir',
  chooseDate: 'Choisir une date',
  chooseTime: 'Choisir une heure',
  chooseSeveral: 'Choisir',
  keepOne: CatchCopy.english.keepOne,
  pickUpTo: CatchCopy.english.pickUpTo,
  outsideLimits: CatchCopy.english.outsideLimits,
);

Widget _app(Widget child, {CatchCopy? copy}) => MaterialApp(
  theme: CatchTheme.light,
  builder: (context, app) =>
      copy == null ? app! : CatchCopyScope(copy: copy, child: app!),
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'pieces say the scope\'s words, and follow a change of language',
    (tester) async {
      const search = CatchSearchField(value: 'Taylor');
      await tester.pumpWidget(_app(search, copy: CatchCopy.english));
      expect(findByTooltip('Clear Search'), findsOneWidget);

      await tester.pumpWidget(_app(search, copy: _french));
      await pumpUi(tester);
      expect(findByTooltip('Effacer Rechercher'), findsOneWidget);
    },
  );

  testWidgets('without a scope pieces speak plain English', (tester) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      _app(
        Form(
          key: form,
          child: const CatchField.input(
            title: 'Name',
            contract: CatchContractFieldConstraints(
              path: 'name',
              required: true,
            ),
          ),
        ),
      ),
    );
    form.currentState!.validate();
    await pumpUi(tester);
    expect(find.text('Name is required'), findsOneWidget);
  });

  testWidgets('words passed to one piece win over the scope', (tester) async {
    await tester.pumpWidget(
      _app(
        CatchSearchField(copy: CatchCopy.english.search, value: 'Taylor'),
        copy: _french,
      ),
    );
    expect(findByTooltip('Clear Search'), findsOneWidget);
  });

  testWidgets('a picker takes its words from above the navigator', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showCatchDatePicker(
              context: context,
              initialDate: DateTime(2027, 1, 4),
              firstDate: DateTime(2027),
              lastDate: DateTime(2028),
            ),
            child: const Text('Open'),
          ),
        ),
        copy: _french,
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpUi(tester);
    expect(find.text('Choisir une date'), findsOneWidget);
    expect(find.text('Annuler'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
