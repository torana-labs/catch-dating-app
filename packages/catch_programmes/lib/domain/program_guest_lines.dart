import 'package:meta/meta.dart';

/// Why a typed line cannot be added as it stands.
enum ProgramGuestLineIssue {
  /// A phone or email with nobody's name.
  noName,

  /// A phone number without its country code. The country is never guessed.
  phoneCountryCode,

  /// More than a name, one phone and one email.
  unreadPart,

  nameTooLong,

  /// The same name is typed on an earlier line.
  repeated,

  /// Someone on the guest list already has this name.
  alreadyListed,

  /// Past the most guests one list may add.
  tooMany,
}

/// One guest typed or pasted by hand: a name, and a phone or email when the
/// line has them.
@immutable
class ProgramGuestLine {
  const ProgramGuestLine({
    required this.number,
    required this.name,
    this.phoneE164,
    this.email,
    this.issue,
    this.detail,
  });

  /// The line's place in the text, from 1, blank lines counted.
  final int number;
  final String name;
  final String? phoneE164;
  final String? email;
  final ProgramGuestLineIssue? issue;

  /// The part of the line [issue] is about.
  final String? detail;

  /// The `importProgramManifest` row.
  Map<String, Object?> toManifestRow() => {
    'displayName': name,
    'phoneE164': ?phoneE164,
    'email': ?email,
  };
}

/// The most rows `importProgramManifest` takes.
const maxProgramGuestLines = 500;
const _maxNameLength = 140;

final _email = RegExp(r'[^\s,;<>()]+@[^\s,;<>()]+\.[^\s,;<>()]+');
final _phone = RegExp(r'\+?\(?\d[\d\s().-]{5,}\d');
final _bullet = RegExp(r'^\s*(?:[-*•–]\s*|\d{1,3}[.)]\s+)');
final _separator = RegExp(r'[,;\t|]+');
final _edges = RegExp(r'^[\s:<>()\-–]+|[\s:<>()\-–]+$');

/// Reads guests typed or pasted one per line: "Name", or a name with a
/// phone number and an email after it, however they are separated. Bullets
/// and list numbers are dropped. A line that cannot be added says why, and
/// nothing is guessed: no country code, and no merging of equal names.
List<ProgramGuestLine> readProgramGuestLines(
  String text, {
  Iterable<String> existingNames = const [],
}) {
  final listed = {for (final name in existingNames) _key(name)};
  final typed = <String>{};
  final lines = <ProgramGuestLine>[];
  for (final (index, raw) in text.split(RegExp(r'\r\n|\r|\n')).indexed) {
    if (raw.trim().isEmpty) continue;
    var rest = raw.replaceFirst(_bullet, '');
    String? take(RegExp pattern) {
      final match = pattern.firstMatch(rest);
      if (match == null) return null;
      rest = rest.replaceRange(match.start, match.end, ',');
      return match.group(0);
    }

    final email = take(_email);
    final phone = take(_phone);
    final digits = phone?.replaceAll(RegExp('[^0-9]'), '');
    final parts = [
      for (final part in rest.split(_separator))
        if (part.replaceAll(_edges, '') case final value when value.isNotEmpty)
          value.replaceAll(RegExp(r'\s+'), ' '),
    ];
    final name = parts.firstOrNull ?? '';
    final (ProgramGuestLineIssue? issue, String? detail) = switch (null) {
      _ when name.isEmpty => (ProgramGuestLineIssue.noName, null),
      _ when parts.length > 1 => (ProgramGuestLineIssue.unreadPart, parts[1]),
      _ when name.length > _maxNameLength => (
        ProgramGuestLineIssue.nameTooLong,
        null,
      ),
      _
          when phone != null &&
              (!phone.startsWith('+') ||
                  digits!.startsWith('0') ||
                  digits.length > 15) =>
        (ProgramGuestLineIssue.phoneCountryCode, phone.trim()),
      _ when typed.contains(_key(name)) => (
        ProgramGuestLineIssue.repeated,
        name,
      ),
      _ when listed.contains(_key(name)) => (
        ProgramGuestLineIssue.alreadyListed,
        name,
      ),
      _ when lines.length >= maxProgramGuestLines => (
        ProgramGuestLineIssue.tooMany,
        null,
      ),
      _ => (null, null),
    };
    if (name.isNotEmpty) typed.add(_key(name));
    lines.add(
      ProgramGuestLine(
        number: index + 1,
        name: name,
        phoneE164: phone == null ? null : '+$digits',
        email: email,
        issue: issue,
        detail: detail,
      ),
    );
  }
  return lines;
}

/// Names compare the way the server compares them: case and spacing aside.
String _key(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
