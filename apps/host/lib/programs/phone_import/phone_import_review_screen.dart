import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_submission_controller.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_guest_section.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_saved_review_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Shared review view. Without a canonical submission controller this remains
/// an explicitly labelled demo with sharing permanently disabled.
class PhoneImportReviewScreen extends StatelessWidget {
  const PhoneImportReviewScreen({
    super.key,
    required this.controller,
    required this.weddingName,
    this.submission,
    this.onReloadSaved,
  });

  final PhoneImportController controller;
  final String weddingName;
  final PhoneImportSubmissionController? submission;
  final VoidCallback? onReloadSaved;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, ?submission]),
    builder: (context, _) {
      final l10n = context.l10n;
      final entries = controller.entries;
      final sharedPhones = controller.sharedPhones;
      final live = submission;
      final frozen =
          live?.batch != null &&
          {
            PhoneImportSubmissionPhase.sharing,
            PhoneImportSubmissionPhase.retry,
            PhoneImportSubmissionPhase.completed,
          }.contains(live?.phase);
      final rowIssues = live?.result?.rowErrors ?? const [];
      return CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('phone-import-review-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.phoneImportTitle,
            back: live == null ? null : const CatchTopBarBack(),
          ),
          body: CatchPageBody.screen(
            lane: CatchPageBodySize.reading,
            children: [
              CatchStack(
                children: [
                  if (live == null)
                    CatchBanner(
                      title: l10n.phoneImportDemoTitle,
                      message: l10n.phoneImportDemoMessage,
                      icon: CatchIcons.info,
                      tone: CatchBannerTone.warning,
                    )
                  else
                    CatchBanner(
                      key: const ValueKey('phone-import-status'),
                      title: switch (live.phase) {
                        PhoneImportSubmissionPhase.completed =>
                          l10n.phoneImportCompletedTitle,
                        PhoneImportSubmissionPhase.retry =>
                          l10n.phoneImportRetryTitle,
                        PhoneImportSubmissionPhase.ready =>
                          l10n.phoneImportReadyTitle,
                        PhoneImportSubmissionPhase.sharing =>
                          l10n.phoneImportSharingTitle,
                        PhoneImportSubmissionPhase.recovery =>
                          l10n.phoneImportRecoveryTitle,
                        _ => l10n.phoneImportPrivacyTitle,
                      },
                      message: switch (live.phase) {
                        PhoneImportSubmissionPhase.completed =>
                          l10n.phoneImportCompletedMessage(
                            wedding: weddingName,
                          ),
                        PhoneImportSubmissionPhase.retry =>
                          l10n.phoneImportRetryMessage,
                        PhoneImportSubmissionPhase.recovery =>
                          l10n.phoneImportRecoveryMessage,
                        PhoneImportSubmissionPhase.sharing =>
                          l10n.phoneImportSharingMessage,
                        _ => l10n.phoneImportPrivacyMessage,
                      },
                      icon: CatchIcons.info,
                      tone: live.phase == PhoneImportSubmissionPhase.completed
                          ? CatchBannerTone.success
                          : CatchBannerTone.neutral,
                    ),
                  if (live?.error case final error?)
                    CatchBanner(
                      key: const ValueKey('phone-import-error'),
                      message: appErrorMessage(
                        error,
                        l10n: l10n,
                        context: AppErrorContext.event,
                      ),
                      icon: CatchIcons.info,
                      tone: CatchBannerTone.warning,
                    ),
                  for (final issue in rowIssues)
                    CatchBanner(
                      message: l10n.phoneImportGuestIssue(
                        number: issue.index + 1,
                        message: issue.message,
                      ),
                      icon: CatchIcons.info,
                      tone: CatchBannerTone.warning,
                    ),
                ],
              ),
              CatchSection(
                title: weddingName,
                note: l10n.phoneImportProgramCollaborators,
                children: [CatchText(l10n.phoneImportChooseMessage)],
              ),
              if (!frozen)
                CatchSection(
                  title: l10n.phoneImportSelectGuests,
                  children: [
                    CatchStack(
                      children: [
                        CatchText(
                          l10n.phoneImportPickerHelp,
                          variant: CatchTextVariant.bodySmall,
                          tone: CatchTextTone.secondary,
                        ),
                        CatchButton(
                          key: const ValueKey('phone-import-pick'),
                          label: entries.isEmpty
                              ? l10n.phoneImportChooseContacts
                              : l10n.phoneImportAddContacts,
                          onPressed: controller.interactionLocked
                              ? null
                              : controller.pickContacts,
                          status: controller.picking
                              ? CatchButtonStatus.loading
                              : CatchButtonStatus.idle,
                          fullWidth: true,
                        ),
                        if (controller.notice case final notice?)
                          Semantics(
                            liveRegion: true,
                            child: CatchBanner(
                              key: const ValueKey('phone-import-notice'),
                              message: switch (notice) {
                                PhoneImportNotice.cancelled =>
                                  l10n.phoneImportCancelled,
                                PhoneImportNotice.denied =>
                                  l10n.phoneImportDenied,
                                PhoneImportNotice.unavailable =>
                                  l10n.phoneImportPickerUnavailable,
                                PhoneImportNotice.failed =>
                                  l10n.phoneImportPickerFailed,
                                PhoneImportNotice.tooMany =>
                                  l10n.phoneImportPickerLimit,
                                PhoneImportNotice.reviewLimit =>
                                  l10n.phoneImportReviewLimit,
                                PhoneImportNotice.empty =>
                                  l10n.phoneImportEmptySelection,
                              },
                              icon: CatchIcons.info,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              if (frozen)
                PhoneImportSavedReviewSection(batch: live!.batch!)
              else if (entries.isEmpty)
                CatchSection(
                  whenEmpty: CatchEmptyReason.fillsItself(
                    title: l10n.emptyImportFromContactsTitle,
                  ),
                  children: const [],
                )
              else
                CatchStack(
                  gap: CatchStackGap.g16,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: CatchText(
                        l10n.phoneImportReviewCount(count: entries.length),
                        variant: CatchTextVariant.sectionTitle,
                      ),
                    ),
                    if (sharedPhones.isNotEmpty)
                      CatchBanner(
                        key: const ValueKey('phone-import-shared-phones'),
                        message: l10n.phoneImportSharedNumber,
                        icon: CatchIcons.info,
                        tone: CatchBannerTone.warning,
                      ),
                    CatchStack(
                      gap: CatchStackGap.g24,
                      children: [
                        for (final (index, entry) in entries.indexed)
                          PhoneImportGuestSection(
                            key: ValueKey(entry.id),
                            entry: entry,
                            guestNumber: index + 1,
                            busy: controller.interactionLocked,
                            sharedPhone:
                                entry.selectedPhone != null &&
                                sharedPhones.contains(
                                  phoneSelectionKey(
                                    entry.phoneForImport ??
                                        entry.selectedPhone!,
                                  ),
                                ),
                            onRename: (value) =>
                                controller.rename(entry.id, value),
                            onChoosePhone: (value) =>
                                controller.choosePhone(entry.id, value),
                            onInternationalPhoneChanged: (value) => controller
                                .reviewInternationalPhone(entry.id, value),
                            onFamilySideChanged: (value) =>
                                controller.assignFamilySide(entry.id, value),
                            onHouseholdChanged: (value) =>
                                controller.assignHousehold(entry.id, value),
                            onRemove: () => controller.remove(entry.id),
                          ),
                      ],
                    ),
                  ],
                ),
              if (!frozen)
                CatchButton(
                  key: const ValueKey('phone-import-add-member'),
                  label: l10n.phoneImportAddMember,
                  variant: CatchButtonVariant.secondary,
                  onPressed:
                      controller.interactionLocked || entries.length >= 100
                      ? null
                      : () => controller.addHouseholdMember(name: ''),
                  fullWidth: true,
                ),
              if (!frozen)
                CatchSection(
                  title: l10n.phoneImportReviewSharing,
                  children: [
                    CatchStack(
                      children: [
                        CatchCheckboxInput(
                          key: const ValueKey('phone-import-sharing'),
                          value: controller.sharingConfirmed,
                          onChanged:
                              entries.isEmpty || controller.interactionLocked
                              ? null
                              : controller.confirmSharing,
                          label: l10n.phoneImportConsent(wedding: weddingName),
                          description: l10n.phoneImportNoOwnership,
                        ),
                        if (entries.isNotEmpty &&
                            entries.any((entry) => !entry.valid))
                          CatchBanner(
                            key: const ValueKey('phone-import-needs-review'),
                            message: l10n.phoneImportNeedsReview,
                            icon: CatchIcons.info,
                            tone: CatchBannerTone.warning,
                          ),
                        if (live != null)
                          CatchButton(
                            key: const ValueKey('phone-import-preview'),
                            label: l10n.phoneImportPreview,
                            variant: CatchButtonVariant.secondary,
                            onPressed: live.canPreview ? live.preview : null,
                            status:
                                live.phase ==
                                    PhoneImportSubmissionPhase.previewing
                                ? CatchButtonStatus.loading
                                : CatchButtonStatus.idle,
                            fullWidth: true,
                          ),
                        if (live == null)
                          CatchText(
                            l10n.phoneImportUnavailable,
                            variant: CatchTextVariant.bodySmall,
                            tone: CatchTextTone.secondary,
                          ),
                        CatchButton(
                          key: const ValueKey('phone-import-share'),
                          label: l10n.phoneImportShare,
                          onPressed: live?.canShare == true
                              ? live!.share
                              : null,
                          fullWidth: true,
                        ),
                      ],
                    ),
                  ],
                ),
              if ((!frozen && entries.isNotEmpty) ||
                  live?.phase == PhoneImportSubmissionPhase.recovery ||
                  live?.canRetry == true)
                CatchStack(
                  gap: CatchStackGap.g8,
                  children: [
                    if (!frozen && entries.isNotEmpty)
                      CatchButton(
                        key: const ValueKey('phone-import-discard'),
                        label: l10n.phoneImportDiscard,
                        variant: CatchButtonVariant.quiet,
                        onPressed: controller.interactionLocked
                            ? null
                            : controller.discard,
                      ),
                    if (live?.phase == PhoneImportSubmissionPhase.recovery)
                      CatchButton(
                        label: l10n.phoneImportReload,
                        onPressed: onReloadSaved,
                        fullWidth: true,
                      ),
                    if (live?.canRetry == true) ...[
                      CatchButton(
                        key: const ValueKey('phone-import-retry'),
                        label: l10n.phoneImportRetry,
                        onPressed: live!.retry,
                        fullWidth: true,
                      ),
                      CatchButton(
                        key: const ValueKey('phone-import-dismiss'),
                        label: l10n.phoneImportDismiss,
                        variant: CatchButtonVariant.quiet,
                        onPressed: () => _dismissSaved(context, live),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );

  Future<void> _dismissSaved(
    BuildContext context,
    PhoneImportSubmissionController live,
  ) async {
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(context.l10n),
      title: context.l10n.phoneImportDismissTitle,
      message: context.l10n.phoneImportDismissMessage,
      confirmLabel: context.l10n.phoneImportDismiss,
      danger: true,
    );
    if (confirmed == true) await live.dismissPending();
  }
}
