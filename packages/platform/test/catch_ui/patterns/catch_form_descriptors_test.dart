import 'dart:async';

import 'package:catch_kernel/labelled.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CatchFormList maps rows through one accordion and save', (
    tester,
  ) async {
    final pendingSave = Completer<bool>();
    _Patch? savedPatch;

    await tester.pumpWidget(
      _wrap(
        CatchFormList<_Patch>(
          fieldCopy: catchFieldCopy(AppLocalizationsEn()),
          title: 'About you',
          rows: [
            CatchFormReadRow<_Patch>(
              id: 'identity',
              icon: CatchIcons.person,
              label: 'Identity',
              body: 'Verified',
            ),
            CatchFormSingleChoiceRow<_Patch, _Option>(
              itemLabel: (value) => value.label,
              id: 'city',
              icon: CatchIcons.location,
              label: 'City',
              values: _Option.values,
              value: _Option.mumbai,
              patchForValue: (value) => _Patch(value?.label),
            ),
          ],
          onSave: (patch) {
            savedPatch = patch;
            return pendingSave.future;
          },
          errorTextBuilder: (_, error) => error.toString(),
        ),
      ),
    );

    expect(find.text('About you'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);

    await tester.tap(find.text('City'));
    await _pumpFieldMotion(tester);
    expect(find.text('Delhi').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Delhi'));
    await _pumpFieldMotion(tester);
    expect(savedPatch?.value, 'Delhi');
    expect(find.byKey(const ValueKey('catch-field-spinner')), findsOneWidget);

    pendingSave.complete(true);
    await tester.pump();
    await _pumpFieldMotion(tester);
    expect(find.byKey(const ValueKey('catch-field-spinner')), findsNothing);
  });

  testWidgets('a row names what is picked in the order of its choices, and '
      'leaves out what its record does not take', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CatchFormList<_Patch>(
          fieldCopy: catchFieldCopy(AppLocalizationsEn()),
          rows: [
            CatchFormMultiChoiceRow<_Patch, String>(
              itemLabel: (value) => value,
              id: 'languages',
              icon: CatchIcons.web,
              label: 'Languages',
              values: const ['English', 'Hindi', 'Tamil'],
              selected: const ['Hindi', 'English'],
              contract: const CatchContractFieldConstraints(
                path: 'languages',
                itemEnumValues: ['English', 'Hindi'],
              ),
              contractValue: (value) => value,
              patchForValues: (values) => _Patch(values.join()),
            ),
          ],
          onSave: (_) async => true,
          errorTextBuilder: (_, error) => error.toString(),
        ),
      ),
    );

    expect(find.text('English · Hindi'), findsOneWidget);
    expect(find.text('Tamil'), findsNothing);
  });

  test('descriptor family preserves typed patch factories', () {
    final text = CatchFormTextRow<_Patch>(
      validationCopy: catchFormValidationCopy(AppLocalizationsEn()),
      id: 'name',
      icon: CatchIcons.person,
      label: 'Name',
      currentValue: 'Before',
      patchForValue: (value) => _Patch(value as String),
    );
    final multi = CatchFormMultiChoiceRow<_Patch, _Option>(
      itemLabel: (value) => value.label,
      id: 'cities',
      icon: CatchIcons.location,
      label: 'Cities',
      values: _Option.values,
      selected: const [_Option.mumbai],
      patchForValues: (values) =>
          _Patch(values.map((item) => item.label).join()),
    );
    expect(text.patchForValue('After').value, 'After');
    expect(multi.patchForValues(_Option.values).value, 'MumbaiDelhi');
  });

  testWidgets('text rows default to explicit confirmation', (tester) async {
    _Patch? savedPatch;

    await tester.pumpWidget(
      _wrap(
        CatchFormList<_Patch>(
          fieldCopy: catchFieldCopy(AppLocalizationsEn()),
          rows: [
            CatchFormTextRow<_Patch>(
              validationCopy: catchFormValidationCopy(AppLocalizationsEn()),
              id: 'name',
              icon: CatchIcons.person,
              label: 'Name',
              currentValue: 'Before',
              patchForValue: (value) => _Patch(value as String),
            ),
          ],
          onSave: (patch) async {
            savedPatch = patch;
            return true;
          },
          errorTextBuilder: (_, error) => error.toString(),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('catch-field-done')), findsNothing);

    await tester.tap(find.text('Name'));
    await _pumpFieldMotion(tester);

    expect(find.byKey(const ValueKey('catch-field-cancel')), findsOneWidget);
    expect(find.byKey(const ValueKey('catch-field-done')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('catch-field-text-entry')),
      'After',
    );
    await tester.tap(find.byKey(const ValueKey('catch-field-done')));
    await tester.pump();

    expect(savedPatch?.value, 'After');
  });

  testWidgets('a form section can preserve on-blur text commits', (
    tester,
  ) async {
    _Patch? savedPatch;

    await tester.pumpWidget(
      _wrap(
        CatchFormList<_Patch>(
          fieldCopy: catchFieldCopy(AppLocalizationsEn()),
          textCommitMode: CatchFormListMode.onBlur,
          rows: [
            CatchFormTextRow<_Patch>(
              validationCopy: catchFormValidationCopy(AppLocalizationsEn()),
              id: 'name',
              icon: CatchIcons.person,
              label: 'Name',
              currentValue: 'Before',
              patchForValue: (value) => _Patch(value as String),
            ),
          ],
          onSave: (patch) async {
            savedPatch = patch;
            return true;
          },
          errorTextBuilder: (_, error) => error.toString(),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('catch-field-done')), findsNothing);

    final input = find.byKey(const ValueKey('catch-field-text-entry'));
    await tester.enterText(input, 'After');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(savedPatch?.value, 'After');
    expect(find.byKey(const ValueKey('catch-field-done')), findsNothing);
  });
}

class _Patch {
  const _Patch(this.value);

  final String? value;
}

enum _Option implements Labelled {
  mumbai('Mumbai'),
  delhi('Delhi');

  const _Option(this.label);

  @override
  final String label;
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

Future<void> _pumpFieldMotion(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(CatchFieldTokens.reveal);
  await tester.pump();
}
