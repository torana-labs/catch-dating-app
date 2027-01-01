import 'dart:async';

import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_programmes/data/phone_contact_picker.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_contact_reference.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_number.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class SyntheticPicker implements PhoneContactPicker {
  PhoneContactPickerResult result = PhoneContactPickerResult(
    PhoneContactPickerStatus.selected,
  );
  Completer<PhoneContactPickerResult>? pending;
  int calls = 0;
  @override
  Future<PhoneContactPickerResult> pickContacts() {
    calls++;
    return pending?.future ?? Future.value(result);
  }
}

PhoneContact contact(String id, String name, List<String> values) =>
    PhoneContact(
      localId: id,
      displayName: name,
      numbers: values
          .map((value) => PhoneContactNumber(value: value, label: 'mobile'))
          .toList(),
    );
void main() {
  test(
    'selected contact references are stable only in the same account and wedding',
    () {
      String reference(String actor, String program, String local) =>
          phoneContactReferenceId(
            accountId: actor,
            programId: program,
            localContactId: local,
          );
      final original = reference('client', 'wedding', 'synthetic-native-id');
      expect(reference('client', 'wedding', 'synthetic-native-id'), original);
      expect(
        reference('parent', 'wedding', 'synthetic-native-id'),
        isNot(original),
      );
      expect(
        reference('client', 'other-wedding', 'synthetic-native-id'),
        isNot(original),
      );
      expect(
        reference('client', 'wedding', 'different-native-id'),
        isNot(original),
      );
      expect(original, isNot(contains('synthetic-native-id')));
      expect(RegExp(r'^[A-Za-z0-9_-]{8,120}$').hasMatch(original), isTrue);
    },
  );

  late SyntheticPicker picker;
  late PhoneImportController controller;
  setUp(() {
    picker = SyntheticPicker();
    controller = PhoneImportController(picker: picker);
  });
  tearDown(() => controller.dispose());
  Future<void> select(List<PhoneContact> contacts) async {
    picker.result = PhoneContactPickerResult(
      PhoneContactPickerStatus.selected,
      contacts,
    );
    await controller.pickContacts();
  }

  List<String> names(List<PhoneImportEntry> entries) => [
    for (final entry in entries) entry.displayName,
  ];

  test('each person sits where they are: ready, to choose or to fix', () async {
    await select([
      contact('one', 'Asha', ['+12025550101']),
      contact('many', 'Dad', ['+12025550102', '+12025550103']),
      contact('local', 'Ravi', ['202-555-0104']),
      contact('none', 'Caterer', []),
      contact('nameless', '', ['+12025550105']),
    ]);
    expect(names(controller.ready), ['Asha']);
    expect(names(controller.toChoose), ['Dad']);
    expect(names(controller.toFix), ['Ravi', 'Caterer', '']);
    expect(
      [for (final entry in controller.toFix) entry.problem],
      [
        PhoneImportEntryProblem.countryCode,
        PhoneImportEntryProblem.number,
        PhoneImportEntryProblem.name,
      ],
    );
    controller
      ..tickPhone(controller.toChoose.single.id, '+12025550103')
      ..reviewInternationalPhone(
        controller.toFix.first.id,
        '+1 (202) 555-0104',
      );
    expect(names(controller.ready), ['Asha', 'Dad', 'Ravi']);
  });

  test('choosing another number drops the one typed over it', () async {
    await select([
      contact('local', 'Synthetic guest', ['202-555-0100', '202-555-0101']),
    ]);
    final id = controller.entries.single.id;
    controller
      ..tickPhone(id, '202-555-0100')
      ..reviewInternationalPhone(id, '+1 (202) 555-0100');
    expect(controller.entries.single.phoneForImport, '+12025550100');
    controller
      ..tickPhone(id, '202-555-0100')
      ..tickPhone(id, '202-555-0101');
    expect(controller.entries.single.phoneForImport, isNull);
    controller.tickPhone(id, '+12025550999');
    expect(controller.entries.single.selectedPhone, '202-555-0101');
    expect(controller.entries.single.backupPhone, isNull);
  });

  test(
    'in an Indian wedding one whole number is chosen for the host',
    () async {
      controller = PhoneImportController(
        picker: picker,
        homeDialCode: indiaDialCode,
      );
      await select([
        contact('one', 'Asha', ['98765 43210']),
        contact('two', 'Dad', ['12345', '098765 43211', '+91 98765 43211']),
        contact('three', 'Priya', ['98765 43212', '98765 43213']),
        contact('four', 'Ravi', ['12345']),
      ]);
      expect(
        [for (final entry in controller.ready) entry.phoneForImport],
        ['+919876543210', '+919876543211'],
      );
      expect(names(controller.toChoose), ['Priya']);
      expect(controller.toFix.single.problem, PhoneImportEntryProblem.digits);
    },
  );

  test('ticks fill invites, then the backup, and never leave a gap', () async {
    await select([
      contact('one', 'Dad', ['+12025550101', '+12025550102', '+12025550103']),
    ]);
    final id = controller.entries.single.id;
    (String?, String?) kept() {
      final entry = controller.entry(id)!;
      return (entry.phoneForImport, entry.backupForImport);
    }

    void tick(int number) => controller.tickPhone(id, '+1202555010$number');
    tick(2);
    expect(kept(), ('+12025550102', null));
    tick(1);
    expect(kept(), ('+12025550102', '+12025550101'));
    tick(3);
    expect(kept(), ('+12025550102', '+12025550103'));
    tick(2);
    expect(kept(), ('+12025550103', null));
    tick(1);
    tick(1);
    expect(kept(), ('+12025550103', null));
    tick(3);
    expect(controller.entry(id)!.stage, PhoneImportEntryStage.chooseNumber);
  });

  test('two people with one number stay apart and say so', () async {
    await select([
      contact('one', 'Asha', ['+1 (202) 555-0101']),
      contact('two', 'Ravi', ['+12025550101']),
      contact('three', 'Mira', ['+12025550102']),
    ]);
    expect(controller.entries, hasLength(3));
    expect(controller.sharedPhones, {'+12025550101'});
    expect(
      [for (final e in controller.entries) controller.sharesPhone(e)],
      [true, true, false],
    );
  });

  test(
    'picking someone again keeps their edits and brings new numbers',
    () async {
      await select([
        contact('one', 'Asha', ['+12025550101']),
      ]);
      final id = controller.entries.single.id;
      controller
        ..rename(id, 'Asha Shah')
        ..assignHousehold(id, 'Shah household')
        ..assignFamilySide(id, PhoneImportFamilySide.partnerOne);
      await select([
        contact('one', 'Asha', ['+12025550101', '+12025550102']),
      ]);
      final entry = controller.entries.single;
      expect(entry.id, id);
      expect(entry.numbers, hasLength(2));
      expect(entry.displayName, 'Asha Shah');
      expect(entry.household, 'Shah household');
      expect(entry.familySide, PhoneImportFamilySide.partnerOne);
    },
  );

  test('adding someone takes them out and counts them; picking them again does '
      'not bring them back', () async {
    final people = [
      contact('one', 'Asha', ['+12025550101']),
      contact('two', 'Ravi', ['+12025550102']),
    ];
    await select(people);
    controller.markAdded([controller.entries.first.id]);
    expect(names(controller.entries), ['Ravi']);
    expect((controller.added, controller.total), (1, 2));
    await select(people);
    expect(names(controller.entries), ['Ravi']);
    expect(controller.notice, PhoneImportNotice.alreadyAdded);
  });

  test('a refusal waits under Needs a fix until something changes', () async {
    await select([
      contact('one', 'Asha', ['+12025550101']),
    ]);
    final id = controller.entries.single.id;
    controller.markIssues({id: 'Synthetic refusal'});
    expect(controller.ready, isEmpty);
    expect(controller.toFix.single.issue, 'Synthetic refusal');
    controller.rename(id, 'Asha Shah');
    expect(names(controller.ready), ['Asha Shah']);
  });

  test(
    'someone typed by hand needs only a name of a length the list takes',
    () {
      final id = controller.addHouseholdMember(name: '')!;
      expect(controller.toFix.single.problem, PhoneImportEntryProblem.name);
      controller.rename(id, 'x' * 141);
      expect(controller.toFix.single.problem, PhoneImportEntryProblem.length);
      controller.rename(id, 'Synthetic child');
      expect(controller.ready.single.phoneForImport, isNull);
    },
  );

  test('a pile holds as many as it says and refuses more', () async {
    List<PhoneContact> lot(int from) => [
      for (var n = from; n < from + 100; n++)
        contact('c$n', 'Guest $n', ['+1202555${1000 + n}']),
    ];
    for (final from in [0, 100, 200]) {
      await select(lot(from));
    }
    expect(controller.entries, hasLength(PhoneImportController.limit));
    await select(lot(300));
    expect(controller.entries, hasLength(PhoneImportController.limit));
    expect(controller.notice, PhoneImportNotice.reviewLimit);
    expect(controller.addHouseholdMember(name: 'One more'), isNull);
  });

  for (final status in [
    PhoneContactPickerStatus.cancelled,
    PhoneContactPickerStatus.denied,
    PhoneContactPickerStatus.failed,
  ]) {
    test('$status keeps the pile and never loops', () async {
      await select([
        contact('one', 'Asha', ['+12025550101']),
      ]);
      picker.result = PhoneContactPickerResult(status);
      await controller.pickContacts();
      expect(controller.ready, hasLength(1));
      expect(controller.notice, isNotNull);
      expect(picker.calls, 2);
    });
  }

  test('a picker that throws keeps the pile and can be tried again', () async {
    await select([
      contact('one', 'Synthetic guest', ['+12025550101']),
    ]);
    final entry = controller.entries.single;
    picker.pending = Completer();
    final pick = controller.pickContacts();
    expect(controller.picking, isTrue);
    picker.pending!.completeError(PlatformException(code: 'native_failure'));
    await pick;
    expect(controller.notice, PhoneImportNotice.failed);
    expect(controller.picking, isFalse);
    expect(controller.entries.single, same(entry));
    picker.pending = null;
    await controller.pickContacts();
    expect(controller.notice, isNull);
    expect(picker.calls, 3);
  });

  test(
    'the pile can change while the picker is open, and it opens once',
    () async {
      await select([
        contact('one', 'Asha', ['+12025550101']),
      ]);
      picker.pending = Completer();
      final future = controller.pickContacts();
      await controller.pickContacts();
      controller
        ..rename(controller.entries.single.id, 'Asha Sen')
        ..addHouseholdMember(name: 'Synthetic child');
      expect(picker.calls, 2);
      picker.pending!.complete(
        PhoneContactPickerResult(PhoneContactPickerStatus.selected, [
          contact('two', 'Ravi', ['+12025550102']),
        ]),
      );
      await future;
      expect(names(controller.entries), [
        'Asha Sen',
        'Synthetic child',
        'Ravi',
      ]);
      expect(controller.picking, isFalse);
    },
  );

  test('clearing the list ignores a pick still on its way', () async {
    controller.addHouseholdMember(name: 'Synthetic child');
    picker.pending = Completer();
    final future = controller.pickContacts();
    controller.discard({controller.entries.single.id});
    picker.pending!.complete(
      PhoneContactPickerResult(PhoneContactPickerStatus.selected, [
        contact('one', 'Asha', ['+12025550101']),
      ]),
    );
    await future;
    expect(controller.entries, isEmpty);
  });
}
