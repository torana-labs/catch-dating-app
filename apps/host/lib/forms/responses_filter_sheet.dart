import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Narrows one form's answers: which published version they answered, and
/// what they answered to the questions the form lets the host filter by.
/// Answer filters show for every version, or for one chosen version, as
/// the server only compares answers to one version's questions. Reset all
/// clears both.
class HostResponsesFilterSheet extends StatelessWidget {
  const HostResponsesFilterSheet({
    super.key,
    required this.version,
    required this.options,
    required this.answers,
    required this.onVersion,
    required this.onAnswers,
    required this.onReset,
  });

  /// The form's published versions and the one listed; null hides them.
  final HostResponsesVersion? version;
  final List<HostFormResponseFilterOption> options;

  /// The values chosen per question id.
  final Map<String, Set<String>> answers;

  /// Lists one published version, or every version for null.
  final ValueChanged<int?> onVersion;
  final void Function(String questionId, Set<String> values) onAnswers;

  /// Clears every filter; null when nothing is narrowed.
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final version = this.version;
    final maxQuestions =
        CatchContractConstraints
            .listOrganizerFormResponsesCallablePayloadAnswerFilters
            .maxItems ??
        options.length;
    final maxValues = CatchContractConstraints
        .listOrganizerFormResponsesCallablePayloadAnswerFiltersItemsValues
        .maxItems;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            if (version != null)
              CatchChoiceField<int>(
                key: const ValueKey<String>('response-version'),
                label: l10n.hostFormsResponsesVersionTitle,
                // Versions count from 1, so 0 is all of them.
                value: version.selected ?? 0,
                options: [
                  CatchSelectionMenuItem(
                    value: 0,
                    label: l10n.hostFormsResponsesAllVersions,
                  ),
                  for (var number = version.published; number >= 1; number--)
                    CatchSelectionMenuItem(
                      value: number,
                      label: l10n.hostFormsResponsesVersion(version: number),
                    ),
                ],
                onChanged: (number) => onVersion(number == 0 ? null : number),
              ),
            if (version == null || version.selected != null)
              for (final option in options)
                CatchMultiChoiceField<String>(
                  key: ValueKey<String>('response-filter-${option.questionId}'),
                  label: option.label,
                  values: answers[option.questionId] ?? const {},
                  optional: true,
                  help:
                      maxValues != null &&
                          (answers[option.questionId]?.length ?? 0) >= maxValues
                      ? l10n.hostResponseFilterSelectionLimit(count: maxValues)
                      : null,
                  options: [
                    for (final MapEntry(key: value, value: label)
                        in option.options.entries)
                      CatchSelectionMenuItem(value: value, label: label),
                  ],
                  onChanged:
                      !answers.containsKey(option.questionId) &&
                          answers.length >= maxQuestions
                      ? null
                      : (values) => onAnswers(
                          option.questionId,
                          maxValues == null
                              ? values
                              : values.take(maxValues).toSet(),
                        ),
                ),
          ],
        ),
      ],
      title: l10n.hostMessagesFilter,
      action: onReset == null
          ? null
          : CatchSectionAction(
              label: l10n.hostFiltersResetAll,
              onPressed: onReset,
            ),
      secondary: CatchDockAction(
        label: l10n.hostMessagesFilterDone,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}
