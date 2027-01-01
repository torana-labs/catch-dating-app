import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/domain/host_community_membership.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_kernel/phone_display.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One answer in board order: the person and where they stand, their
/// answers, the payment taken with it, and the team note.
class HostResponseBody extends StatelessWidget {
  const HostResponseBody({
    super.key,
    required this.state,
    this.failure,
    required this.note,
    required this.onNote,
    required this.onOpenFile,
    this.onMembership,
    this.onOpenPayment,
  });

  final HostResponseState state;

  /// What went wrong with a button of the top bar, on a page without a dock.
  final String? failure;

  /// The team note; the screen owns it and sends it with a review.
  final String note;
  final ValueChanged<String> onNote;
  final ValueChanged<HostFormAssetDownload> onOpenFile;

  /// Runs the membership decision the state offers.
  final ValueChanged<HostCommunityMembershipAction>? onMembership;

  /// Opens the payment's details: status, amounts, times and references.
  final VoidCallback? onOpenPayment;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostResponseState>(
      data: state.status == HostResponseStatus.loading
          ? const CatchData.loading()
          : CatchData.ready(state),
      sample: hostResponseSample,
      sectionsBuilder: (state) {
        final name = state.name ?? l10n.hostFormsAnonymous;
        final review = state.review;
        final badge = review != null
            ? CatchBadge(
                label: hostFormReviewText(l10n, review),
                tone: hostFormReviewTone(review),
              )
            : state.withdrawn
            ? CatchBadge(
                label: hostFormReviewText(
                  l10n,
                  HostApplicationReviewStatus.withdrawn,
                ),
              )
            : null;
        return [
          if (failure case final failure?)
            CatchNotice.inline(body: failure, tone: CatchNoticeTone.danger),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g16,
            align: CatchStackAlign.center,
            children: [
              CatchAvatar.system(
                size: CatchAvatarSize.xl,
                name: state.name ?? '',
              ),
              Expanded(
                child: CatchStack(
                  gap: CatchStackGap.g6,
                  children: [
                    if (badge != null)
                      CatchStack(
                        direction: CatchStackDirection.row,
                        children: [badge],
                      ),
                    CatchText(name, variant: CatchTextVariant.titleBar),
                    for (final fact in state.facts)
                      CatchText(
                        phoneForReading(fact),
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
                  ],
                ),
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostFormsResponseAnswers,
            empty: l10n.hostFormsResponseNoAnswers,
            children: [
              for (final answer in state.answers)
                if (answer.files.isEmpty)
                  CatchFactRow(
                    label: answer.question,
                    value: answer.answer ?? l10n.hostFormsResponseBlank,
                  )
                else
                  for (final file in answer.files) ...[
                    if (state.fileFailure == file.downloadUrl)
                      CatchNotice.inline(
                        body: l10n.hostFormsResponseFileFailed,
                        tone: CatchNoticeTone.danger,
                      ),
                    CatchFactRow(
                      label: answer.question,
                      value: file.fileName,
                      action: CatchRowEndAction(
                        label: l10n.hostFormsResponseOpenFile,
                        semanticLabel:
                            '${l10n.hostFormsResponseOpenFile} ${file.fileName}',
                        onPressed: () => onOpenFile(file),
                      ),
                    ),
                  ],
            ],
          ),
          if (state.payment case final payment?)
            CatchSection(
              children: [
                CatchLinkRow(
                  key: const ValueKey<String>('host-response-payment'),
                  title: l10n.hostFormsResponsePayment,
                  support: payment,
                  onTap: onOpenPayment,
                ),
              ],
            ),
          if (state.membership case final membership?)
            CatchSection(
              title: l10n.hostFormsMembershipTitle,
              children: [
                CatchFactRow(
                  label: switch (membership.state) {
                    HostCommunityMembershipState.active =>
                      l10n.hostFormsMembershipActive,
                    HostCommunityMembershipState.revoked =>
                      l10n.hostFormsMembershipRevoked,
                    HostCommunityMembershipState.none =>
                      l10n.hostFormsMembershipNone,
                  },
                  value: switch (membership.state) {
                    HostCommunityMembershipState.active =>
                      l10n.hostFormsMembershipActiveBody,
                    _ when membership.needsApproval =>
                      l10n.hostFormsMembershipNeedsApproval,
                    _ => l10n.hostFormsMembershipGrantBody,
                  },
                ),
                if (state.membershipError case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.applications,
                  ),
                if (membership.action case final action?)
                  CatchLinkRow(
                    key: const ValueKey<String>('host-response-membership'),
                    title: action == HostCommunityMembershipAction.grant
                        ? l10n.hostFormsMembershipGrant
                        : l10n.hostFormsMembershipRevokeSave,
                    destructive: action == HostCommunityMembershipAction.revoke,
                    busy: state.membershipBusy,
                    onTap: () => onMembership?.call(action),
                  ),
              ],
            ),
          if (state.showNote)
            CatchFormScope(
              limits: _limits,
              child: CatchSection(
                children: [
                  CatchTextField.paragraph(
                    key: const ValueKey<String>('host-response-note'),
                    field: _ResponseField.note,
                    label: l10n.hostFormsResponseNote,
                    help: l10n.hostFormsResponseNotePlaceholder,
                    lines: 2,
                    value: note,
                    onChanged: onNote,
                  ),
                ],
              ),
            ),
        ];
      },
    );
  }
}

enum _ResponseField { note }

final _limits = <Object, CatchFieldLimits>{
  _ResponseField.note: CatchContractConstraints
      .reviewOrganizerApplicationCallablePayloadReviewNote
      .limits
      .whenGiven,
};
