import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Future<void> _pumpFieldMotion(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(CatchMotion.base);
  await tester.pump();
}

void main() {
  test('a text row checks its text with the words it is given', () {
    final row = CatchFormTextRow<String>(
      id: 'name',
      icon: CatchIcons.person,
      label: 'Name',
      currentValue: '',
      contract: const CatchContractFieldConstraints(
        path: 'test.name',
        required: true,
        minLength: 2,
      ),
      patchForValue: (value) => value as String,
    );

    final words = CatchCopy.english.field.validation;
    expect(row.validate('', words), 'Name is required');
    expect(row.validate('A', words), 'Name must be at least 2 characters');
    expect(row.validate('Aarav', words), isNull);
  });

  testWidgets('a text that is too short is not saved, and says why', (
    tester,
  ) async {
    String? saved;
    await tester.pumpWidget(
      _app(
        CatchFormList<String>(
          rows: [
            CatchFormTextRow<String>(
              id: 'name',
              icon: CatchIcons.person,
              label: 'Name',
              currentValue: 'Before',
              contract: const CatchContractFieldConstraints(
                path: 'test.name',
                minLength: 2,
              ),
              patchForValue: (value) => value as String,
            ),
          ],
          onSave: (patch) async {
            saved = patch;
            return true;
          },
          errorTextBuilder: (_, error) => error.toString(),
        ),
      ),
    );

    await tester.tap(find.text('Name'));
    await _pumpFieldMotion(tester);
    await tester.enterText(
      find.byKey(const ValueKey('catch-field-text-entry')),
      'A',
    );
    await tester.tap(find.byKey(const ValueKey('catch-field-done')));
    await _pumpFieldMotion(tester);
    expect(find.text('Name must be at least 2 characters'), findsOneWidget);
    expect(saved, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('catch-field-text-entry')),
      'After',
    );
    await tester.tap(find.byKey(const ValueKey('catch-field-done')));
    await _pumpFieldMotion(tester);
    expect(saved, 'After');
  });

  testWidgets(
    'choice labels preserve plain-value single and multiple patches',
    (tester) async {
      final saved = <Object?>[];
      await tester.pumpWidget(
        _app(
          CatchFormList<Object?>(
            rows: [
              CatchFormSingleChoiceRow<Object?, int>(
                id: 'single',
                icon: CatchIcons.person,
                label: 'Single',
                values: const [1, 2],
                value: 1,
                itemLabel: (value) => 'Option $value',
                patchForValue: (value) => value,
              ),
              CatchFormMultiChoiceRow<Object?, int>(
                id: 'multiple',
                icon: CatchIcons.people,
                label: 'Multiple',
                values: const [3, 4],
                selected: const [3],
                itemLabel: (value) => 'Item $value',
                patchForValues: (values) => values,
              ),
            ],
            onSave: (patch) async {
              saved.add(patch);
              return true;
            },
            errorTextBuilder: (_, error) => error.toString(),
          ),
        ),
      );

      await tester.tap(find.text('Single'));
      await _pumpFieldMotion(tester);
      await tester.tap(find.text('Option 2').hitTestable());
      await _pumpFieldMotion(tester);
      expect(saved, [2]);

      await tester.tap(find.text('Multiple'));
      await _pumpFieldMotion(tester);
      await tester.tap(find.text('Item 4').hitTestable());
      await tester.tap(find.byKey(const ValueKey('catch-field-done')));
      await _pumpFieldMotion(tester);
      expect(saved, [
        2,
        [3, 4],
      ]);
    },
  );
}
