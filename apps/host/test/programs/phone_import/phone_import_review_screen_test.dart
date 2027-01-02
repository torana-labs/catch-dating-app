import 'dart:async';

import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_review_screen.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_people_section.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_person_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/phone_contact_picker.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_number.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _wedding = 'Asha & Ravi · sample wedding';

PhoneContact _person(String name, List<String> numbers) => PhoneContact(
  localId: 'sample-$name',
  displayName: name,
  numbers: [
    for (final number in numbers)
      PhoneContactNumber(value: number, label: 'Mobile'),
  ],
);

void main() {
  Future<PhoneImportController> open(
    WidgetTester tester,
    List<PhoneContact> people, {
    String? homeDialCode,
  }) async {
    final controller = PhoneImportController(
      picker: _Picker(people),
      homeDialCode: homeDialCode,
    );
    addTearDown(controller.dispose);
    await _mount(tester, controller);
    if (people.isNotEmpty) await _tap(tester, 'phone-import-pick');
    return controller;
  }

  testWidgets('people sit under what they need, with why', (tester) async {
    await open(tester, [
      _person('Rhea', ['+1 2025550106']),
      _person('Dad', ['+1 202 555 0107', '+1 202 555 0108', '0755 0109']),
      _person('Priya', ['0755 0110']),
      _person('Caterer', []),
    ]);
    expect(find.text('4 left to check'), findsOneWidget);
    expect(
      find.text('Only on this phone. Your team can’t see these.'),
      findsOneWidget,
    );
    for (final (section, name, why) in [
      ('phone-import-ready', 'Rhea', '+1 2025550106'),
      ('phone-import-choose', 'Dad', '3 numbers'),
      ('phone-import-fix', 'Priya', '0755 0110 · no country code'),
      ('phone-import-fix', 'Caterer', 'No number saved'),
    ]) {
      final under = find.byKey(ValueKey<String>(section));
      await tester.ensureVisible(find.text(name));
      expect(
        find.descendant(of: under, matching: find.text(name)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: under, matching: find.text(why)),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a number without its country opens under India’s and is '
      'the host’s to change', (tester) async {
    final controller = await open(tester, [
      _person('Priya', ['98765 43210']),
    ]);
    await tester.tap(find.text('Priya'));
    await pumpFeatureUi(tester);
    expect(find.text('+91'), findsOneWidget);
    // Looking is not choosing: nothing about her has changed yet.
    expect(controller.toFix, hasLength(1));
    await _edit(tester, 'phone-import-number', '9876543211');
    expect(controller.ready.single.phoneForImport, '+919876543211');
    await _edit(tester, 'phone-import-name', 'Priya Nair');
    await _edit(tester, 'phone-import-household', 'Nair household');
    expect(controller.entries.single.displayName, 'Priya Nair');
    expect(controller.entries.single.household, 'Nair household');
    await _tap(tester, 'phone-import-remove');
    expect(controller.entries, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a number shown whole can be added as it is', (tester) async {
    final controller = await open(tester, [
      _person('Priya', ['98765 43210']),
    ]);
    unawaited(
      showCatchBottomSheet<bool>(
        context: tester.element(find.text('Priya')),
        builder: (_) => PhoneImportPersonSheet(
          controller: controller,
          entryId: controller.entries.single.id,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await _tap(tester, 'phone-import-person-add');
    expect(controller.ready.single.phoneForImport, '+919876543210');
  });

  testWidgets('two of many numbers are kept, with what each is good for', (
    tester,
  ) async {
    final controller = await open(tester, homeDialCode: indiaDialCode, [
      _person('Dad', [
        '98765 43210',
        '+91 98765 43210',
        '0731 400 0000',
        '12345',
        '98765 43211',
      ]),
    ]);
    await tester.tap(find.text('Dad'));
    await pumpFeatureUi(tester);
    expect(find.text('Dad has 5 numbers'), findsOneWidget);
    for (final hint in [
      'same as one above',
      'landline, takes no messages',
      'digits missing',
    ]) {
      expect(find.text('Mobile · $hint'), findsOneWidget);
    }
    // The first tick is where invites go; the next is the backup.
    await _tap(tester, 'phone-import-tick-98765 43211');
    expect(find.text('Invites go here · Mobile'), findsOneWidget);
    await _tap(tester, 'phone-import-tick-12345');
    await _tap(tester, 'phone-import-tick-98765 43210');
    expect(find.text('Backup · Mobile'), findsOneWidget);
    expect(find.byKey(const ValueKey('phone-import-number')), findsNothing);
    final dad = controller.entries.single;
    expect(dad.phoneForImport, '+919876543211');
    expect(dad.backupForImport, '+919876543210');
    await _tap(tester, 'phone-import-person-add');
    expect(find.text('+91 98765 43211 and a backup'), findsOneWidget);
  });

  testWidgets('someone started by hand and left without a name is not kept', (
    tester,
  ) async {
    final controller = await open(tester, []);
    await _tap(tester, 'phone-import-add-member');
    Navigator.of(
      tester.element(find.byKey(const ValueKey('phone-import-person-sheet'))),
    ).pop();
    await pumpFeatureUi(tester);
    expect(controller.entries, isEmpty);
    expect(find.text('Nobody picked yet'), findsOneWidget);
  });

  testWidgets('a long section shows a few and then the rest', (tester) async {
    await open(tester, [
      for (var n = 0; n < 8; n++) _person('Guest $n', ['+1202555010$n']),
    ]);
    expect(find.byKey(const ValueKey('phone-import-ready')), findsOneWidget);
    expect(find.textContaining('Guest '), findsNWidgets(5));
    await tester.ensureVisible(find.text('Show 3 more'));
    await tester.pump();
    await tester.tap(find.text('Show 3 more'));
    await pumpFeatureUi(tester);
    expect(find.textContaining('Guest '), findsNWidgets(8));
    expect(find.byType(PhoneImportPeopleSection), findsOneWidget);
  });

  testWidgets('clearing the list asks first', (tester) async {
    final controller = await open(tester, [
      _person('Rhea', ['+1 2025550106']),
    ]);
    await _tap(tester, 'phone-import-discard');
    await tester.tap(find.text('Cancel'));
    await pumpFeatureUi(tester);
    expect(controller.entries, hasLength(1));
    await _tap(tester, 'phone-import-discard');
    await tester.tap(find.text('Remove'));
    await pumpFeatureUi(tester);
    expect(controller.entries, isEmpty);
  });

  for (final (status, words) in [
    (PhoneContactPickerStatus.cancelled, 'Nobody new was picked.'),
    (PhoneContactPickerStatus.denied, 'This phone didn’t allow it'),
    (PhoneContactPickerStatus.unavailable, 'Contacts open in the'),
    (PhoneContactPickerStatus.failed, 'We couldn’t read those contacts'),
    (PhoneContactPickerStatus.tooMany, 'Pick up to 100 people'),
  ]) {
    testWidgets('$status says so once and lets the host try again', (
      tester,
    ) async {
      final picker = _Picker([], status: status);
      final controller = PhoneImportController(picker: picker);
      addTearDown(controller.dispose);
      await _mount(tester, controller);
      await _tap(tester, 'phone-import-pick');
      expect(picker.calls, 1);
      expect(find.textContaining(words), findsOneWidget);
      await _tap(tester, 'phone-import-pick');
      expect(picker.calls, 2);
    });
  }

  testWidgets('the open picker holds up nothing but itself', (tester) async {
    final picker = _Picker([])..pending = Completer();
    final controller = PhoneImportController(picker: picker)
      ..addHouseholdMember(name: 'Mira Rao');
    addTearDown(controller.dispose);
    await _mount(tester, controller);
    await _tap(tester, 'phone-import-pick', settle: false);
    await _tap(tester, 'phone-import-pick', settle: false);
    expect(picker.calls, 1);
    await tester.tap(find.text('Mira Rao'));
    await pumpFeatureUi(tester);
    await _edit(tester, 'phone-import-name', 'Mira Sen');
    picker.pending!.complete(
      PhoneContactPickerResult(PhoneContactPickerStatus.cancelled),
    );
    await pumpFeatureUi(tester);
    expect(controller.entries.single.displayName, 'Mira Sen');
  });

  testWidgets('a side can be chosen and taken out again', (tester) async {
    final controller = await open(tester, [
      _person('Rhea', ['+1 2025550106']),
    ]);
    await tester.tap(find.text('Rhea'));
    await pumpFeatureUi(tester);
    await _tap(tester, 'phone-import-family');
    await tester.tap(find.text('Both sides'));
    await pumpFeatureUi(tester);
    expect(controller.entries.single.familySide, PhoneImportFamilySide.both);
    await tester.tap(find.byTooltip('Clear Whose side'));
    await pumpFeatureUi(tester);
    expect(
      controller.entries.single.familySide,
      PhoneImportFamilySide.unassigned,
    );
  });

  for (final scale in [1.0, 2.0]) {
    for (final size in [const Size(390, 812), const Size(1024, 1000)]) {
      testWidgets('fits at $size with text at $scale in both themes', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final controller = PhoneImportController(
          picker: _Picker([
            _person('Lakshmi Venkataraman Subramaniam', ['+1 2025550106']),
            _person('Dad', ['+1 202 555 0107', '+1 202 555 0108']),
            _person('Priya', ['0755 0110']),
          ]),
        );
        addTearDown(controller.dispose);
        await controller.pickContacts();
        for (final theme in [AppTheme.light, AppTheme.dark]) {
          await _mount(tester, controller, scale: scale, theme: theme);
          await tester.ensureVisible(find.text('Dad'));
          await tester.pump();
          await tester.tap(find.text('Dad'));
          await pumpFeatureUi(tester);
          final add = find.byKey(const ValueKey('phone-import-person-add'));
          await tester.ensureVisible(add);
          await pumpFeatureUi(tester);
          expect(add.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        }
      });
    }
  }
}

Future<void> _mount(
  WidgetTester tester,
  PhoneImportController controller, {
  double scale = 1,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: PhoneImportReviewScreen(
        controller: controller,
        weddingName: _wedding,
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _tap(WidgetTester tester, String key, {bool settle = true}) async {
  final target = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  settle ? await pumpFeatureUi(tester) : await tester.pump();
}

Future<void> _edit(WidgetTester tester, String key, String value) async {
  final field = find.byKey(ValueKey<String>(key));
  final input = find.descendant(
    of: field,
    matching: find.byType(TextField),
    matchRoot: true,
  );
  await tester.ensureVisible(input);
  await tester.enterText(input, value);
  await pumpFeatureUi(tester);
}

class _Picker implements PhoneContactPicker {
  _Picker(this.people, {this.status = PhoneContactPickerStatus.selected});
  final List<PhoneContact> people;
  final PhoneContactPickerStatus status;
  Completer<PhoneContactPickerResult>? pending;
  int calls = 0;
  @override
  Future<PhoneContactPickerResult> pickContacts() async {
    calls++;
    return pending?.future ?? PhoneContactPickerResult(status, people);
  }
}
