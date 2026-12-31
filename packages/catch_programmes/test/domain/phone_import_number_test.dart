import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a number saved without its code takes India\u2019s only at home', () {
    for (final (raw, e164, kind) in [
      ('98765 43210', '+919876543210', PhoneImportNumberKind.usable),
      ('098765-43210', '+919876543210', PhoneImportNumberKind.usable),
      ('91 98765 43210', '+919876543210', PhoneImportNumberKind.usable),
      ('+91 098765 43210', '+919876543210', PhoneImportNumberKind.usable),
      ('0091 98765 43210', '+919876543210', PhoneImportNumberKind.usable),
      ('+1 (202) 555-0100', '+12025550100', PhoneImportNumberKind.usable),
      ('0044 20 7946 0000', '+442079460000', PhoneImportNumberKind.usable),
      ('0731 400 0000', '+917314000000', PhoneImportNumberKind.landline),
      ('98765', null, PhoneImportNumberKind.short),
      ('+91 98765', null, PhoneImportNumberKind.short),
      ('98765 43210 22', null, PhoneImportNumberKind.unreadable),
      ('+12', null, PhoneImportNumberKind.unreadable),
    ]) {
      expect(readPhoneImportNumber(raw, homeDialCode: indiaDialCode), (
        e164: e164,
        kind: kind,
      ), reason: raw);
    }
    expect(readPhoneImportNumber('98765 43210'), (
      e164: null,
      kind: PhoneImportNumberKind.countryCode,
    ));
    expect(readPhoneImportNumber('+91 98765 43210').e164, '+919876543210');
  });

  test('the second number goes out only when it is another one', () {
    final entry = PhoneImportEntry(
      id: 'person-0001',
      displayName: 'Dad',
      homeDialCode: indiaDialCode,
      numbers: const [
        PhoneContactNumber(value: '98765 43210'),
        PhoneContactNumber(value: '+91 98765 43210'),
        PhoneContactNumber(value: '98765 43211'),
      ],
      selectedPhone: '98765 43210',
    );
    expect(entry.sameAs(entry.numbers[0]), isNull);
    expect(entry.sameAs(entry.numbers[1]), same(entry.numbers[0]));
    expect(
      entry.copyWith(backupPhone: '+91 98765 43210').backupForImport,
      isNull,
    );
    expect(
      entry.copyWith(backupPhone: '98765 43211').backupForImport,
      '+919876543211',
    );
  });
}
