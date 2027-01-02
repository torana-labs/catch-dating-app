import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_host_app/forms/host_form_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _Rule {
  minLength,
  maxLength,
  minNumber,
  maxNumber,
  minSelections,
  maxSelections,
  maxFiles,
  maxFileSize,
  customError,
}

/// Every rule may be left out.
final _ruleLimits = <Object, CatchFieldLimits>{
  _Rule.minLength: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationMinLength
      .limits,
  _Rule.maxLength: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationMaxLength
      .limits,
  _Rule.minNumber: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationMinNumber
      .limits,
  _Rule.maxNumber: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationMaxNumber
      .limits,
  _Rule.minSelections: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationMinSelections
      .limits,
  _Rule.maxSelections: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationMaxSelections
      .limits,
  _Rule.maxFiles: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationMaxFileCount
      .limits,
  _Rule.maxFileSize: const CatchFieldLimits(min: 1, max: 25),
  _Rule.customError: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsValidationCustomError
      .limits,
};

/// The file types a guest can send.
const _fileTypes = {
  'image/jpeg': 'JPEG',
  'image/png': 'PNG',
  'image/webp': 'WebP',
  'application/pdf': 'PDF',
};

const _bytesPerMegabyte = 1024 * 1024;

/// The answer rules a question of [question]'s kind can have: length and text
/// format for text, a range for numbers, the earliest and latest date, how
/// many choices, files and their size and types, then the message every kind
/// shows when an answer breaks a rule. Each edit hands the whole rule set to
/// [onChanged].
class HostFormRulesSection extends StatelessWidget {
  const HostFormRulesSection({
    super.key,
    required this.question,
    required this.onChanged,
  });

  final HostFormQuestion question;
  final ValueChanged<HostFormQuestionValidation> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = DateTime.now();
    final rules = question.validation;
    return CatchFormScope(
      limits: _ruleLimits,
      child: CatchSection(
        title: l10n.hostFormsQuestionRules,
        children: [
          ...switch (question.kind) {
            HostFormQuestionKind.shortText || HostFormQuestionKind.longText => [
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-min-length'),
                field: _Rule.minLength,
                label: l10n.hostFormMinimumLength,
                value: rules.minLength,
                onChanged: (value) =>
                    onChanged(rules.copyWith(minLength: value?.toInt())),
              ),
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-max-length'),
                field: _Rule.maxLength,
                label: l10n.hostFormMaximumLength,
                value: rules.maxLength,
                onChanged: (value) =>
                    onChanged(rules.copyWith(maxLength: value?.toInt())),
              ),
              CatchChoiceField<HostFormPatternPreset>(
                key: const ValueKey<String>('host-form-rule-pattern'),
                label: l10n.hostFormPatternLabel,
                value: rules.patternPreset,
                placeholder: l10n.hostFormPatternNone,
                optional: true,
                options: [
                  for (final preset in HostFormPatternPreset.values)
                    CatchSelectionMenuItem(
                      value: preset,
                      label: hostFormPatternLabel(context, preset),
                    ),
                ],
                onChanged: (preset) =>
                    onChanged(rules.copyWith(patternPreset: preset)),
              ),
            ],
            HostFormQuestionKind.number => [
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-min-number'),
                field: _Rule.minNumber,
                label: l10n.hostFormMinimumNumber,
                value: rules.minNumber,
                decimals: 3,
                signed: true,
                onChanged: (value) =>
                    onChanged(rules.copyWith(minNumber: value)),
              ),
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-max-number'),
                field: _Rule.maxNumber,
                label: l10n.hostFormMaximumNumber,
                value: rules.maxNumber,
                decimals: 3,
                signed: true,
                onChanged: (value) =>
                    onChanged(rules.copyWith(maxNumber: value)),
              ),
            ],
            HostFormQuestionKind.date => [
              CatchDateField(
                key: const ValueKey<String>('host-form-rule-earliest-date'),
                label: l10n.hostFormEarliestDate,
                value: _day(rules.earliestDate),
                optional: true,
                opensOn: now,
                first: DateTime(1900),
                last: DateTime(now.year + 100, 12, 31),
                onChanged: (day) =>
                    onChanged(rules.copyWith(earliestDate: _isoDay(day))),
              ),
              CatchDateField(
                key: const ValueKey<String>('host-form-rule-latest-date'),
                label: l10n.hostFormLatestDate,
                value: _day(rules.latestDate),
                optional: true,
                opensOn: now,
                first: DateTime(1900),
                last: DateTime(now.year + 100, 12, 31),
                onChanged: (day) =>
                    onChanged(rules.copyWith(latestDate: _isoDay(day))),
              ),
            ],
            HostFormQuestionKind.multiChoice => [
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-min-selections'),
                field: _Rule.minSelections,
                label: l10n.hostFormMinimumSelections,
                value: rules.minSelections,
                onChanged: (value) =>
                    onChanged(rules.copyWith(minSelections: value?.toInt())),
              ),
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-max-selections'),
                field: _Rule.maxSelections,
                label: l10n.hostFormMaximumSelections,
                value: rules.maxSelections,
                onChanged: (value) =>
                    onChanged(rules.copyWith(maxSelections: value?.toInt())),
              ),
            ],
            HostFormQuestionKind.file => [
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-max-files'),
                field: _Rule.maxFiles,
                label: l10n.hostFormMaximumFiles,
                value: rules.maxFileCount,
                onChanged: (value) =>
                    onChanged(rules.copyWith(maxFileCount: value?.toInt())),
              ),
              CatchNumberField(
                key: const ValueKey<String>('host-form-rule-max-file-size'),
                // No contract: the record counts bytes, at most 25 MB of them.
                field: _Rule.maxFileSize,
                label: l10n.hostFormMaximumFileMegabytes,
                unit: 'MB',
                value: switch (rules.maxFileSizeBytes) {
                  null => null,
                  final bytes => bytes ~/ _bytesPerMegabyte,
                },
                onChanged: (value) => onChanged(
                  rules.copyWith(
                    maxFileSizeBytes: value == null
                        ? null
                        : value.toInt() * _bytesPerMegabyte,
                  ),
                ),
              ),
              CatchMultiChoiceField<String>(
                key: const ValueKey<String>('host-form-rule-mime-types'),
                label: l10n.hostFormAllowedFileTypes,
                help: l10n.hostFormAllowedFileTypesHelp,
                optional: true,
                values: rules.allowedMimeTypes.toSet(),
                options: [
                  // A type saved before this list keeps its place.
                  for (final type in {
                    ..._fileTypes.keys,
                    ...rules.allowedMimeTypes,
                  })
                    CatchSelectionMenuItem(
                      value: type,
                      label: _fileTypes[type] ?? type,
                    ),
                ],
                onChanged: (types) => onChanged(
                  rules.copyWith(allowedMimeTypes: types.toList()..sort()),
                ),
              ),
            ],
            _ => const <Widget>[],
          },
          CatchTextField(
            key: const ValueKey<String>('host-form-rule-custom-error'),
            field: _Rule.customError,
            label: l10n.hostFormCustomError,
            value: rules.customError ?? '',
            onChanged: (value) => onChanged(
              rules.copyWith(customError: value.trim().isEmpty ? null : value),
            ),
          ),
        ],
      ),
    );
  }

  /// A rule keeps a day as 2026-12-31, whatever the phone's time zone.
  static DateTime? _day(String? day) =>
      day == null ? null : DateTime.tryParse(day);

  static String? _isoDay(DateTime? day) =>
      day?.toIso8601String().substring(0, 10);
}
