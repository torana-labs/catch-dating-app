import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final copy = CatchFormValidationCopy(
    requiredMessage: (label) => 'Obligatoire : $label',
    minLengthMessage: (label, count) => '$count caractères minimum : $label',
    maxLengthMessage: (label, count) => '$count caractères maximum : $label',
    patternMessage: (label) => 'Format incorrect : $label',
  );
  const limits = CatchFieldLimits(
    required: true,
    minLength: 3,
    maxLength: 5,
    pattern: r'^[a-z]+$',
  );

  test('a limit speaks in the words it is given, the first one broken', () {
    for (final entry in <String, String?>{
      '   ': 'Obligatoire : Nom',
      'A': '3 caractères minimum : Nom',
      'ABCDEF': '5 caractères maximum : Nom',
      'ABC': 'Format incorrect : Nom',
      'abc': null,
      'abcde': null,
    }.entries) {
      expect(
        limits.problemWith(entry.key, label: 'Nom', copy: copy),
        entry.value,
        reason: 'value ${entry.key}',
      );
    }
  });

  test('optional empty text skips length and pattern messages', () {
    expect(
      const CatchFieldLimits(
        minLength: 3,
        pattern: r'^[a-z]+$',
      ).problemWith('', label: 'Nom', copy: copy),
      isNull,
    );
  });

  test('app adapter retains the existing localized validation messages', () {
    final l10n = AppLocalizationsEn();
    final appCopy = catchFormValidationCopy(l10n);
    for (final entry in <String, String?>{
      '': l10n.coreCatchFormValidationRequired(field: 'Name'),
      'a': l10n.coreCatchFormValidationMinLength(field: 'Name', minLength: 3),
      'abcdef': l10n.coreCatchFormValidationMaxLength(
        field: 'Name',
        maxLength: 5,
      ),
      'ABC': l10n.coreCatchFormValidationPattern(field: 'Name'),
      'abc': null,
    }.entries) {
      expect(
        limits.problemWith(entry.key, label: 'Name', copy: appCopy),
        entry.value,
      );
    }
  });
}
