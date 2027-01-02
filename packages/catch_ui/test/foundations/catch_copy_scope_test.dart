import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/french_words.dart';
import '../support/pump_helpers.dart';
import '../support/tooltip_finder.dart';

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

      await tester.pumpWidget(_app(search, copy: frenchWords));
      await pumpUi(tester);
      expect(findByTooltip('Effacer Rechercher'), findsOneWidget);
    },
  );

  testWidgets('without a scope pieces speak plain English', (tester) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      _app(
        CatchFormScope(
          limits: const {'name': CatchFieldLimits(required: true)},
          child: Form(
            key: form,
            child: CatchTextField(
              label: 'Name',
              field: 'name',
              value: '',
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    form.currentState!.validate();
    await pumpUi(tester);
    expect(find.text('Name is required'), findsOneWidget);
  });

  testWidgets('a schedule says the scope\'s words to a screen reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CatchTimelineList(
          steps: [
            CatchSectionStep(
              title: 'Arrivals',
              status: CatchSectionStepStatus.done,
            ),
            CatchSectionStep(
              title: 'Dinner',
              status: CatchSectionStepStatus.current,
            ),
            CatchSectionStep(
              title: 'Dancing',
              status: CatchSectionStepStatus.next,
            ),
          ],
        ),
        copy: frenchWords,
      ),
    );
    expect(find.bySemanticsLabel('Fait: Arrivals'), findsOneWidget);
    expect(find.bySemanticsLabel('Maintenant: Dinner'), findsOneWidget);
    expect(find.bySemanticsLabel('Ensuite: Dancing'), findsOneWidget);
    handle.dispose();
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
        copy: frenchWords,
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpUi(tester);
    expect(find.text('Choisir une date'), findsOneWidget);
    expect(find.text('Annuler'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
