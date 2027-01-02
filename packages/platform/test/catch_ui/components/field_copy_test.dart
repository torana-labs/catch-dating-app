import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('copy rebuild preserves an in-progress edit and focus', (
    tester,
  ) async {
    final copy = ValueNotifier(_words('First'));
    addTearDown(copy.dispose);
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder<CatchCopy>(
          valueListenable: copy,
          builder: (context, value, child) =>
              CatchCopyScope(copy: value, child: child!),
          child: const CatchField.input(
            key: ValueKey('name'),
            title: 'Name',
            initialValue: 'Original',
            labelMode: CatchFieldLabelTextMode.optional,
            showClearButton: true,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Uncommitted draft');
    await pumpFeatureUi(tester);
    final state = tester.state(find.byKey(const ValueKey('name')));
    final before = tester.widget<EditableText>(find.byType(EditableText));
    expect(before.focusNode.hasFocus, isTrue);
    expect(findByTooltip('First clear Name'), findsOneWidget);

    copy.value = _words('Next');
    await pumpFeatureUi(tester);
    final after = tester.widget<EditableText>(find.byType(EditableText));
    expect(tester.state(find.byKey(const ValueKey('name'))), same(state));
    expect(after.controller, same(before.controller));
    expect(after.controller.text, 'Uncommitted draft');
    expect(after.focusNode, same(before.focusNode));
    expect(after.focusNode.hasFocus, isTrue);
    expect(findByTooltip('Next clear Name'), findsOneWidget);
    expect(findByTooltip('First clear Name'), findsNothing);
    expect(find.text(' · Next optional'), findsOneWidget);
  });

  testWidgets('validation and selection use caller grammar without app l10n', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      _host(
        Form(
          key: form,
          child: Column(
            children: [
              const CatchField.input(
                title: 'Name',
                contract: CatchContractFieldConstraints(
                  path: 'example.name',
                  required: true,
                ),
              ),
              CatchField<String>.select(
                title: 'Language',
                values: const ['one'],
                itemLabelBuilder: (value) => value,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isFalse);
    await pumpFeatureUi(tester);
    expect(find.text('Custom required Name'), findsOneWidget);
  });

  testWidgets('disclosure actions and progress retain distinct caller copy', (
    tester,
  ) async {
    var saving = false;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Column(
              children: [
                CatchField.control(
                  title: 'Choice',
                  body: 'One',

                  disclosureMode: CatchFieldMode.controlledExpanded,
                  onCancel: () {},
                  onSubmit: () {},

                  status: saving
                      ? CatchFieldStatus.saving
                      : CatchFieldStatus.idle,
                  child: const Text('Choices'),
                ),
                CatchField.action(
                  key: const ValueKey('status'),
                  title: 'Status',
                  onTap: null,
                  status: saving
                      ? CatchFieldStatus.saving
                      : CatchFieldStatus.idle,
                ),
              ],
            );
          },
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Custom cancel'), findsOneWidget);
    expect(find.text('Custom done'), findsOneWidget);
    update(() => saving = true);
    await tester.pump();
    final actionBar = tester.widget<CatchFieldActionRow>(
      find.byType(CatchFieldActionRow),
    );
    expect(actionBar.savingLabel, 'Custom working');
    final indicator = tester.widget<CatchFieldStatusIndicator>(
      find.descendant(
        of: find.byKey(const ValueKey('status')),
        matching: find.byType(CatchFieldStatusIndicator),
      ),
    );
    expect(indicator.savingSemanticLabel, 'Custom saving announcement');
    expect(indicator.savedSemanticLabel, 'Custom saved announcement');
  });

  test(
    'app adapter preserves casing, blank-title and explicit-override rules',
    () {
      final english = catchFieldCopy(AppLocalizationsEn());
      final otherLocale = catchFieldCopy(AppLocalizationsEn('fr'));
      expect(english.emptyValueText('  Display Name  '), 'Add display name');
      expect(
        otherLocale.emptyValueText('  Display Name  '),
        'Add Display Name',
      );
      expect(english.clearTooltip(null), 'Clear field');
      expect(english.clearTooltip(''), 'Clear ');
      expect(
        CatchField.resolveEmptyValueText(
          english,
          title: ' Name ',
          emptyValueText: ' name ',
        ),
        'Add name',
      );
      expect(
        CatchField.resolveEmptyValueText(
          english,
          title: 'Name',
          emptyValueText: ' Add your public name ',
        ),
        'Add your public name',
      );
    },
  );
}

// SDK localization only: a field must render without the app's catalog delegate.
Widget _host(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: CatchCopyScope(
    copy: _words('Custom'),
    child: Scaffold(body: child),
  ),
);

/// The kit's English words, with a field's own in [prefix]'s voice.
CatchCopy _words(String prefix) {
  const english = CatchCopy.english;
  return CatchCopy(
    field: _copy(prefix),
    search: english.search,
    datePicker: english.datePicker,
    timePicker: english.timePicker,
    cancel: english.cancel,
    confirm: english.confirm,
    stepDone: english.stepDone,
    stepNow: english.stepNow,
    stepNext: english.stepNext,
    fewer: english.fewer,
    more: english.more,
    noMatches: english.noMatches,
    date: english.date,
    duration: english.duration,
    noName: english.noName,
    chooseOne: english.chooseOne,
    chooseDate: english.chooseDate,
    chooseTime: english.chooseTime,
    chooseSeveral: english.chooseSeveral,
    keepOne: english.keepOne,
    pickUpTo: english.pickUpTo,
    outsideLimits: english.outsideLimits,
  );
}

CatchFieldCopy _copy(String prefix) => CatchFieldCopy(
  label: CatchFieldLabelTextCopy(
    optionalLabel: '$prefix optional',
    optionalSuffix: ' · $prefix optional',
    optionalSemantics: (label) => '$prefix optional $label',
  ),
  validation: CatchFormValidationCopy(
    requiredMessage: (label) => '$prefix required $label',
    minLengthMessage: (label, count) => '$prefix minimum $label $count',
    maxLengthMessage: (label, count) => '$prefix maximum $label $count',
    patternMessage: (label) => '$prefix pattern $label',
  ),
  cancelLabel: '$prefix cancel',
  doneLabel: '$prefix done',
  clearLabel: '$prefix clear',
  savingLabel: '$prefix working',
  savingSemanticLabel: '$prefix saving announcement',
  savedSemanticLabel: '$prefix saved announcement',
  emptyValueText: (title) => '$prefix add $title',
  clearTooltip: (title) => '$prefix clear $title',
);
