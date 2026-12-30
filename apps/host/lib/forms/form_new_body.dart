import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_host_app/forms/form_new_state.dart';
import 'package:catch_host_app/people/parts/host_choice_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A new form: what happens after someone answers, a card per kind and then
/// the templates; or every template, once the host asks for them. One tap
/// makes the form.
class HostFormNewBody extends StatelessWidget {
  const HostFormNewBody({
    super.key,
    required this.state,
    required this.onChoose,
    required this.onTemplates,
    required this.onRetry,
  });

  final HostFormNewState state;

  /// Makes a form from this template and opens its questions.
  final ValueChanged<String> onChoose;
  final VoidCallback onTemplates;

  /// Looks for the templates again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final creating = state.creatingTemplateId;
    return CatchPageBody.screen(
      children: [
        if (state.failed)
          CatchNotice.inline(
            body: l10n.hostFormsNewFailed,
            tone: CatchNoticeTone.danger,
          ),
        if (state.choices.isEmpty)
          // The templates ship with the app, so none is a failure.
          CatchSection.failed(
            title: state.templates
                ? l10n.hostFormsNewTemplatesTitle
                : l10n.hostFormsNewQuestion,
            message: l10n.loadFailedTemplates,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          )
        else
          HostChoiceSection(
            question: state.templates
                ? l10n.hostFormsNewTemplatesTitle
                : l10n.hostFormsNewQuestion,
            children: [
              for (final choice in state.choices)
                HostChoiceCard(
                  key: ValueKey<String>('host-form-new-${choice.templateId}'),
                  title:
                      choice.title ?? hostFormKindLabel(l10n, choice.purpose),
                  body: choice.title == null
                      ? hostFormKindNote(l10n, choice.purpose)
                      : [
                          hostFormKindLabel(l10n, choice.purpose),
                          ?choice.description,
                        ].join(' · '),
                  loading: choice.templateId == creating,
                  onTap: creating != null
                      ? null
                      : () => onChoose(choice.templateId),
                ),
              if (!state.templates)
                HostChoiceCard(
                  key: const ValueKey<String>('host-form-new-templates'),
                  title: l10n.hostFormsNewTemplatesTitle,
                  body: l10n.hostFormsNewTemplatesNote,
                  onTap: creating != null ? null : onTemplates,
                ),
            ],
          ),
      ],
    );
  }
}
