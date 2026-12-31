import 'package:catch_programmes/domain/program_guest_lines.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProgramGuestLine one(String text) => readProgramGuestLines(text).single;

  test('a name alone is enough', () {
    expect(one('Anaya Mehra').toManifestRow(), {'displayName': 'Anaya Mehra'});
  });

  test('a phone and email are read however they are separated', () {
    const row = {
      'displayName': 'Anaya Mehra',
      'phoneE164': '+919800000001',
      'email': 'anaya@example.com',
    };
    for (final text in [
      'Anaya Mehra, +91 98000 00001, anaya@example.com',
      'Anaya Mehra +91 98000-00001 anaya@example.com',
      'Anaya  Mehra\tanaya@example.com\t+919800000001',
      '1. Anaya Mehra - +91 (98000) 00001 <anaya@example.com>',
      '• Anaya Mehra; anaya@example.com; +91.98000.00001',
    ]) {
      final line = one(text);
      expect(line.issue, isNull, reason: text);
      expect(line.toManifestRow(), row, reason: text);
    }
  });

  test('blank lines are skipped and line numbers match the text', () {
    final lines = readProgramGuestLines('Anaya\r\n\r\n  \r\n- Kabir\n');
    expect(
      [for (final line in lines) (line.number, line.name)],
      [(1, 'Anaya'), (4, 'Kabir')],
    );
  });

  test('hyphens, apostrophes and other scripts stay in the name', () {
    for (final name in ["Mary-Jane D'Souza", 'अनया मेहरा', 'Kabir Sen 2']) {
      expect(one(name).name, name);
      expect(one(name).issue, isNull);
    }
  });

  test('a phone without its country code is never guessed', () {
    for (final text in ['Anaya, 98000 00001', 'Anaya, 098000 00001']) {
      expect(one(text).issue, ProgramGuestLineIssue.phoneCountryCode);
    }
    expect(one('Anaya, 98000 00001').detail, '98000 00001');
  });

  test('a line that cannot be added says why', () {
    expect(one('+91 98000 00001').issue, ProgramGuestLineIssue.noName);
    final extra = one('Anaya, Mehra family');
    expect(extra.issue, ProgramGuestLineIssue.unreadPart);
    expect(extra.detail, 'Mehra family');
    expect(one('a' * 141).issue, ProgramGuestLineIssue.nameTooLong);
  });

  test('equal names are pointed out, never merged', () {
    final lines = readProgramGuestLines(
      'Anaya Mehra\nKabir\nanaya  mehra',
      existingNames: ['KABIR '],
    );
    expect(
      [for (final line in lines) line.issue],
      [
        null,
        ProgramGuestLineIssue.alreadyListed,
        ProgramGuestLineIssue.repeated,
      ],
    );
  });

  test('one list adds at most 500 guests', () {
    final lines = readProgramGuestLines(
      [for (var i = 0; i <= maxProgramGuestLines; i++) 'Guest $i'].join('\n'),
    );
    expect(lines[maxProgramGuestLines - 1].issue, isNull);
    expect(lines.last.issue, ProgramGuestLineIssue.tooMany);
  });
}
