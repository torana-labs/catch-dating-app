import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_host_app/forms/host_form_copy.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the host chose in the publish review.
enum HostFormPublishReviewChoice { preview, publish }

/// Shows what will go live before the form is published: its questions,
/// who can answer, what happens after someone answers, the WhatsApp
/// permission it does not ask for, its fee and when it is open.
///
/// Returns Preview or Publish, or null when the host closes the sheet. It
/// runs nothing itself.
Future<HostFormPublishReviewChoice?> showHostFormPublishReview(
  BuildContext context, {
  required HostFormEditorState state,
}) => showCatchBottomSheet<HostFormPublishReviewChoice>(
  context: context,
  builder: (sheetContext) => HostFormPublishReviewSheet(
    state: state,
    onChoose: (choice) => Navigator.of(sheetContext).pop(choice),
  ),
);

/// The publish review, as a sheet.
class HostFormPublishReviewSheet extends StatelessWidget {
  const HostFormPublishReviewSheet({
    super.key,
    required this.state,
    required this.onChoose,
  });

  final HostFormEditorState state;
  final ValueChanged<HostFormPublishReviewChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final definition = state.editor.definition;
    final live = state.editor.form.status == HostFormLifecycleStatus.published;
    final questionCount = definition.sections.fold<int>(
      0,
      (count, section) => count + section.questions.length,
    );
    final payment = definition.payment;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchFactRow(
              label: l10n.hostFormQuestionsTitle,
              value: l10n.hostFormQuestionCount(count: questionCount),
            ),
            CatchFactRow(
              label: l10n.hostFormIdentityLabel,
              value: hostFormIdentityLabel(context, definition.identityPolicy),
            ),
            CatchFactRow(
              label: l10n.hostFormConsequencesTitle,
              value: hostFormBuilderConsequenceSummary(
                context,
                purpose: definition.purpose,
                identityPolicy: definition.identityPolicy,
                consequences: state.editor.form.consequences,
              ),
            ),
            CatchFactRow(
              label: l10n.hostFormMessagingPermissionTitle,
              value: l10n.hostFormConsequenceNoMessagingPermission,
            ),
            CatchFactRow(
              label: l10n.hostFormPaymentTitle,
              value: payment == null
                  ? l10n.hostFormPaymentFree
                  : '${payment.amountText} · ${payment.description}\n'
                        '${payment.refundPolicy}\n'
                        '${l10n.hostFormPaymentPublishHelp}',
            ),
            CatchFactRow(
              label: l10n.hostFormAvailability,
              value: hostFormAvailabilitySummary(context, definition),
            ),
          ],
        ),
      ],
      title: live
          ? l10n.hostFormReviewChangesTitle
          : l10n.hostFormReviewPublishTitle,
      subtitle: l10n.hostFormReviewPublishSubtitle,
      primary: CatchDockAction(
        key: const ValueKey<String>('host-form-review-publish'),
        label: live ? l10n.hostFormPublishChanges : l10n.hostFormPublish,
        onPressed: () => onChoose(HostFormPublishReviewChoice.publish),
      ),
      secondary: CatchDockAction(
        key: const ValueKey<String>('host-form-review-preview'),
        label: l10n.hostFormPreview,
        onPressed: () => onChoose(HostFormPublishReviewChoice.preview),
      ),
    );
  }
}
