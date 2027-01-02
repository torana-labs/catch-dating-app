import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The form as people see it: its title, description and activity tag,
/// then each section the answers so far reach, with every question as the
/// field people fill in. Answers stay on this page, so the logic rules
/// can be tried; the send button is off and nothing is recorded.
class HostFormPreviewBody extends StatefulWidget {
  const HostFormPreviewBody({super.key, required this.definition});

  /// The form; null while it is read.
  final HostFormDefinition? definition;

  @override
  State<HostFormPreviewBody> createState() => _HostFormPreviewBodyState();
}

class _HostFormPreviewBodyState extends State<HostFormPreviewBody> {
  final Map<String, Object?> _answers = {};

  /// Sensitive questions the preview's guest said groups may use.
  final Set<String> _groupingAllowed = {};
  bool _groupingOptedOut = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The form as guests will fill it in, in the guests' voice.
    return CatchRootScope(
      data: CatchRootScope.of(context).copyWith(register: CatchRegister.app),
      child: CatchDataBody<HostFormDefinition>(
        data: switch (widget.definition) {
          null => const CatchData.loading(),
          final definition => CatchData.ready(definition),
        },
        sample: hostFormPreviewSample,
        sectionsBuilder: (definition) {
          final sections = definition.reachableSections(_answers);
          final activity = definition.activityKind;
          return [
            CatchText(
              l10n.hostFormPreviewSubtitle,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchText(
                  definition.title,
                  variant: CatchTextVariant.pageTitle,
                ),
                if (definition.description case final description?)
                  CatchText(description, tone: CatchTextTone.secondary),
                if (definition.appearancePreset ==
                        HostFormAppearancePreset.activity &&
                    activity != null)
                  CatchText(
                    activity,
                    variant: CatchTextVariant.labelAction,
                    tone: CatchTextTone.secondary,
                  ),
              ],
            ),
            for (final section in sections)
              CatchSection(
                key: ValueKey('host-form-preview-section-${section.sectionId}'),
                title: section.title,
                dividers: CatchSectionPlacement.none,
                children: [
                  if (section.description case final description?)
                    CatchText(
                      description,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  for (final question in section.questions) ...[
                    HostFormPreviewField(
                      question: question,
                      answer: _answers[question.questionId],
                      onChanged: (answer) => setState(
                        () => _answers[question.questionId] = answer,
                      ),
                    ),
                    if (question.usedForGrouping)
                      if (question.groupingNeedsOwnYes)
                        CatchFieldLanes.single(
                          child: CatchField.toggle(
                            key: ValueKey(
                              'host-form-preview-groups-${question.questionId}',
                            ),
                            copy: catchFieldCopy(l10n),
                            contractExemption:
                                'A preview choice that is never sent.',
                            title: l10n.hostFormPreviewGroupingAllow,
                            value: _groupingAllowed.contains(
                              question.questionId,
                            ),
                            onChanged: (allowed) => setState(
                              () => allowed
                                  ? _groupingAllowed.add(question.questionId)
                                  : _groupingAllowed.remove(
                                      question.questionId,
                                    ),
                            ),
                          ),
                        )
                      else
                        CatchText(
                          l10n.hostFormPreviewGroupingUsed,
                          variant: CatchTextVariant.bodySmall,
                          tone: CatchTextTone.secondary,
                        ),
                  ],
                ],
              ),
            if (sections.any(
              (section) => section.questions.any(
                (question) =>
                    question.usedForGrouping && !question.groupingNeedsOwnYes,
              ),
            ))
              CatchFieldLanes.single(
                child: CatchField.toggle(
                  key: const ValueKey('host-form-preview-groups-opt-out'),
                  copy: catchFieldCopy(l10n),
                  contractExemption: 'A preview choice that is never sent.',
                  title: l10n.hostFormPreviewGroupingOptOut,
                  value: _groupingOptedOut,
                  onChanged: (optedOut) =>
                      setState(() => _groupingOptedOut = optedOut),
                ),
              ),
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchButton(
                  label: l10n.hostFormPreviewSubmitDisabled,
                  fullWidth: true,
                  onPressed: null,
                ),
                CatchText(
                  l10n.hostFormPreviewNoResponses,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                  align: TextAlign.center,
                ),
              ],
            ),
          ];
        },
      ),
    );
  }
}

/// One question drawn as the field people fill in: text, number, date,
/// phone, email and link as inputs; several choices as chips, one of a few and
/// yes-or-no as a segmented control, and a long list to pick one from as a box
/// that opens it; acknowledgements as switches; files and signatures as their upload and
/// sign rows, which do nothing in a preview.
class HostFormPreviewField extends StatelessWidget
    implements CatchFieldDividerGeometry {
  const HostFormPreviewField({
    super.key,
    required this.question,
    required this.answer,
    required this.onChanged,
  });

  final HostFormQuestion question;
  final Object? answer;
  final ValueChanged<Object?> onChanged;

  @override
  double get fieldDividerLeadingInset => 0;

  /// A question starts on the page's edge, so its section's heading does too.
  @override
  bool get suppressesFieldDividers => true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final optional = !question.required;
    final key = ValueKey('host-form-preview-question-${question.questionId}');
    switch (question.kind) {
      case HostFormQuestionKind.shortText:
      case HostFormQuestionKind.longText:
      case HostFormQuestionKind.date:
      case HostFormQuestionKind.phone:
      case HostFormQuestionKind.email:
      case HostFormQuestionKind.url:
      case HostFormQuestionKind.number:
        return CatchFieldLanes.single(
          child: CatchField.input(
            key: key,
            copy: copy,
            title: question.label,
            initialValue: switch (answer) {
              final String value => value,
              _ => null,
            },
            contractExemption:
                'Organizer-authored fields are validated by the versioned form '
                'contract.',
            helperText: question.helpText,
            labelMode: optional
                ? CatchFieldLabelTextMode.optional
                : CatchFieldLabelTextMode.visible,
            maxLines: question.kind == HostFormQuestionKind.longText ? 5 : 1,
            keyboardType: _keyboard(question.kind),
            onChanged: (value) => onChanged(
              question.kind == HostFormQuestionKind.number
                  ? num.tryParse(value)
                  : value,
            ),
          ),
        );
      case HostFormQuestionKind.singleChoice:
      case HostFormQuestionKind.multiChoice:
        final multiple = question.kind == HostFormQuestionKind.multiChoice;
        final selected = switch (answer) {
          final List<String> values => values.toSet(),
          final String value => {value},
          _ => <String>{},
        };
        // As the form itself does: a long list to pick one from is a box that
        // opens it, anything else stands in view.
        if (!multiple && question.options.length > _mostInView) {
          return CatchChoiceField<String>(
            key: key,
            label: question.label,
            help: question.helpText,
            optional: optional,
            value: selected.firstOrNull,
            options: [
              for (final option in question.options)
                CatchSelectionMenuItem(
                  value: option.value,
                  label: option.label,
                ),
            ],
            onChanged: onChanged,
          );
        }
        return CatchControlField(
          key: key,
          label: question.label,
          help: question.helpText,
          optional: optional,
          child: multiple
              ? CatchChoiceInput<String>(
                  values: [for (final option in question.options) option.value],
                  itemLabelBuilder: (value) => question.options
                      .firstWhere((option) => option.value == value)
                      .label,
                  selected: selected,
                  mode: CatchChipMode.multiple,
                  allowEmptySelection: true,
                  onChanged: (values) => onChanged([...values]),
                )
              : CatchPageTabBar<String>.segmented(
                  label: question.label,
                  selected: selected.firstOrNull,
                  options: [
                    for (final option in question.options)
                      CatchOption(value: option.value, label: option.label),
                  ],
                  onChanged: onChanged,
                ),
        );
      case HostFormQuestionKind.boolean:
        return CatchControlField(
          key: key,
          label: question.label,
          help: question.helpText,
          optional: optional,
          child: CatchPageTabBar<bool>.segmented(
            label: question.label,
            selected: answer is bool ? answer as bool : null,
            options: [
              CatchOption(value: true, label: l10n.hostFormRuleTrue),
              CatchOption(value: false, label: l10n.hostFormRuleFalse),
            ],
            onChanged: onChanged,
          ),
        );
      case HostFormQuestionKind.acknowledgement:
        return CatchFieldLanes.single(
          child: CatchField.toggle(
            key: key,
            copy: copy,
            title: question.label,
            body: question.helpText,
            contractExemption:
                'Organizer-authored boolean fields are validated by the form '
                'contract.',
            value: answer == true,
            onChanged: onChanged,
          ),
        );
      case HostFormQuestionKind.file:
        return CatchFieldLanes.single(
          child: CatchField.action(
            key: key,
            copy: copy,
            title: question.label,
            body: question.helpText,
            icon: CatchIcons.upload,
            placeholder: l10n.hostFormPreviewUploadPlaceholder,
            onTap: null,
          ),
        );
      case HostFormQuestionKind.signature:
        return CatchFieldLanes.single(
          child: CatchField.action(
            key: key,
            copy: copy,
            title: question.label,
            body: question.helpText,
            icon: CatchIcons.note,
            placeholder: l10n.hostFormPreviewSignaturePlaceholder,
            onTap: null,
          ),
        );
    }
  }

  /// The most choices a pick-one question shows in view, as on the form.
  static const _mostInView = 4;

  static TextInputType _keyboard(HostFormQuestionKind kind) => switch (kind) {
    HostFormQuestionKind.phone => TextInputType.phone,
    HostFormQuestionKind.email => TextInputType.emailAddress,
    HostFormQuestionKind.url => TextInputType.url,
    HostFormQuestionKind.number => const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    HostFormQuestionKind.date => TextInputType.datetime,
    _ => TextInputType.text,
  };
}
