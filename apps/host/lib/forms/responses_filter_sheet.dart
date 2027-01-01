import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Narrows one form's answers: where they stand, which published version they
/// answered, and what they answered to the questions the form lets the host
/// filter by.
/// Answer filters show for every version, or for one chosen version, as
/// the server only compares answers to one version's questions. Reset all
/// clears them all.
class HostResponsesFilterSheet extends StatelessWidget {
  const HostResponsesFilterSheet({
    super.key,
    required this.version,
    required this.options,
    required this.answers,
    required this.onVersion,
    required this.onAnswers,
    required this.onReset,
    this.status,
    this.counts = const <HostResponsesFilter, int>{},
    this.onStatus,
    this.onOpenQuery,
  });

  /// The status listed, and how many answers each has; null on Sort, which
  /// lists its piles.
  final HostResponsesFilter? status;
  final Map<HostResponsesFilter, int> counts;
  final ValueChanged<HostResponsesFilter>? onStatus;

  /// Opens a question of its own over the answers; null hides it.
  final VoidCallback? onOpenQuery;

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
    // Offers are one short list, which no version or answer narrows.
    final offers = status == HostResponsesFilter.offered;
    final version = offers ? null : this.version;
    final options = offers
        ? const <HostFormResponseFilterOption>[]
        : this.options;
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
        if (status case final status?)
          CatchSection(
            title: l10n.hostFormsFilterStatus,
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                wrap: true,
                children: [
                  for (final option in HostResponsesFilter.values)
                    CatchChip.selectable(
                      key: ValueKey<String>('response-status-${option.name}'),
                      label: hostResponsesFilterText(l10n, option),
                      count: counts[option],
                      selected: option == status,
                      contractExemption:
                          'A filter of this list; nothing is stored.',
                      onChanged: (_) => onStatus?.call(option),
                    ),
                ],
              ),
            ],
          ),
        if (version != null || options.isNotEmpty)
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
                    key: ValueKey<String>(
                      'response-filter-${option.questionId}',
                    ),
                    label: option.label,
                    values: answers[option.questionId] ?? const {},
                    optional: true,
                    help:
                        maxValues != null &&
                            (answers[option.questionId]?.length ?? 0) >=
                                maxValues
                        ? l10n.hostResponseFilterSelectionLimit(
                            count: maxValues,
                          )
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
        if (onOpenQuery case final open?)
          CatchSection(
            children: [
              CatchLinkRow(
                key: const ValueKey<String>('host-responses-query'),
                title: l10n.hostResponseQueryOpenAnswers,
                icon: CatchIcons.magic,
                onTap: open,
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
