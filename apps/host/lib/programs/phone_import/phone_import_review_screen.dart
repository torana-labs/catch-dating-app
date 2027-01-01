import 'dart:async';

import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_submission_controller.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_people_section.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_person_sheet.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_progress_section.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_saved_review_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Working through the contacts picked for a wedding: who is ready, who needs
/// a number chosen and who needs a fix. Only the ready ones go on the guest
/// list, all at once or one by one, and each leaves the pile as they do.
/// Without a [submission] this is a preview that adds nobody.
class PhoneImportReviewScreen extends StatelessWidget {
  const PhoneImportReviewScreen({
    super.key,
    required this.controller,
    required this.weddingName,
    this.submission,
    this.onReloadSaved,
    this.onAdded,
  });

  final PhoneImportController controller;
  final String weddingName;
  final PhoneImportSubmissionController? submission;
  final VoidCallback? onReloadSaved;

  /// Told how many people just went on the guest list.
  final ValueChanged<int>? onAdded;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, ?submission]),
    builder: (context, _) {
      final l10n = context.l10n;
      final live = submission;
      final locked = controller.interactionLocked;
      final unanswered = live != null && live.canRetry;
      final lost = live?.phase == PhoneImportSubmissionPhase.recovery;
      final ready = controller.ready;
      final adding = live?.phase == PhoneImportSubmissionPhase.adding;
      final onAdd = live == null || locked
          ? null
          : (PhoneImportEntry entry) => unawaited(_add(context, live, entry));
      final nobody = !lost && !unanswered && controller.total == 0;
      final notices = <Widget>[
        if (live?.error case final error?)
          CatchNotice.inline(
            key: const ValueKey<String>('phone-import-error'),
            tone: CatchNoticeTone.warning,
            body: appErrorMessage(
              error,
              l10n: l10n,
              context: AppErrorContext.event,
            ),
          ),
        if (controller.notice case final notice?)
          Semantics(
            liveRegion: true,
            child: CatchNotice.inline(
              key: const ValueKey<String>('phone-import-notice'),
              body: _noticeText(l10n, notice),
            ),
          ),
      ];
      final empty = CatchEmptyState(
        key: const ValueKey<String>('phone-import-empty'),
        icon: CatchIcons.people,
        title: l10n.phoneImportEmptyTitle,
        message: l10n.phoneImportEmptyMessage,
        actions: [
          CatchButton(
            key: const ValueKey<String>('phone-import-pick'),
            label: l10n.phoneImportChooseContacts,
            status: controller.picking
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: locked ? null : controller.pickContacts,
          ),
          CatchButton(
            key: const ValueKey<String>('phone-import-add-member'),
            label: l10n.phoneImportAddMember,
            variant: CatchButtonVariant.secondary,
            onPressed: locked ? null : () => _addMember(context),
          ),
        ],
      );
      return CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('phone-import-review-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            kicker: weddingName,
            title: l10n.phoneImportTitle,
            back: live == null ? null : const CatchTopBarBack(),
            // With nobody picked yet the page's own button is the way in.
            button: nobody
                ? null
                : CatchTopBarButton(
                    key: const ValueKey<String>('phone-import-pick'),
                    label: l10n.phoneImportPick,
                    icon: CatchIcons.add,
                    onPressed: locked ? null : controller.pickContacts,
                    status: controller.picking
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                  ),
          ),
          body: nobody
              ? notices.isEmpty
                    ? empty
                    : CatchPageBody.sections([
                        ...notices,
                        empty,
                      ], lane: CatchPageBodySize.reading)
              : CatchPageBody.screen(
                  lane: CatchPageBodySize.reading,
                  children: [
                    ...notices,
                    if (lost)
                      CatchEmptyState(
                        key: const ValueKey<String>('phone-import-lost'),
                        icon: CatchIcons.info,
                        title: l10n.phoneImportRecoveryTitle,
                        message: l10n.phoneImportRecoveryMessage,
                        actions: [
                          CatchButton(
                            label: l10n.phoneImportReload,
                            onPressed: onReloadSaved,
                          ),
                        ],
                      )
                    else if (unanswered)
                      CatchStack(
                        children: [
                          CatchNotice.inline(
                            key: const ValueKey<String>(
                              'phone-import-unanswered',
                            ),
                            tone: CatchNoticeTone.warning,
                            title: l10n.phoneImportRetryTitle,
                            body: l10n.phoneImportRetryMessage,
                          ),
                          CatchButton(
                            key: const ValueKey<String>('phone-import-retry'),
                            label: l10n.phoneImportRetry,
                            onPressed: () => unawaited(_retry(live)),
                            fullWidth: true,
                          ),
                          CatchButton(
                            key: const ValueKey<String>('phone-import-dismiss'),
                            label: l10n.phoneImportDismiss,
                            variant: CatchButtonVariant.quiet,
                            onPressed: () => unawaited(live.dismissPending()),
                            fullWidth: true,
                          ),
                          PhoneImportSavedReviewSection(batch: live.batch!),
                        ],
                      )
                    else ...[
                      PhoneImportProgressSection(controller: controller),
                      if (ready.isNotEmpty)
                        PhoneImportPeopleSection(
                          key: const ValueKey<String>('phone-import-ready'),
                          title: l10n.phoneImportReady,
                          entries: ready,
                          sharesPhone: controller.sharesPhone,
                          onOpen: locked
                              ? null
                              : (entry) => _open(context, entry),
                          onAdd: onAdd,
                        ),
                      if (controller.toChoose case final people
                          when people.isNotEmpty)
                        PhoneImportPeopleSection(
                          key: const ValueKey<String>('phone-import-choose'),
                          title: l10n.phoneImportChooseANumber,
                          entries: people,
                          sharesPhone: controller.sharesPhone,
                          onOpen: locked
                              ? null
                              : (entry) => _open(context, entry),
                        ),
                      if (controller.toFix case final people
                          when people.isNotEmpty)
                        PhoneImportPeopleSection(
                          key: const ValueKey<String>('phone-import-fix'),
                          title: l10n.phoneImportNeedsFix,
                          entries: people,
                          sharesPhone: controller.sharesPhone,
                          onOpen: locked
                              ? null
                              : (entry) => _open(context, entry),
                        ),
                      CatchStack(
                        gap: CatchStackGap.g8,
                        children: [
                          CatchButton(
                            key: const ValueKey<String>(
                              'phone-import-add-member',
                            ),
                            label: l10n.phoneImportAddMember,
                            variant: CatchButtonVariant.secondary,
                            onPressed: locked
                                ? null
                                : () => _addMember(context),
                            fullWidth: true,
                          ),
                          if (controller.entries.isNotEmpty)
                            CatchButton.text(
                              key: const ValueKey<String>(
                                'phone-import-discard',
                              ),
                              label: l10n.phoneImportDiscard,
                              tone: CatchButtonTone.danger,
                              onPressed: locked
                                  ? null
                                  : () => _discard(context),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
          dock: live == null || lost || unanswered || (ready.isEmpty && !adding)
              ? null
              : CatchDock(
                  placement: CatchDockPlacement.bar,
                  header: CatchText(
                    l10n.phoneImportNoMessage,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                  primary: CatchDockAction(
                    key: const ValueKey<String>('phone-import-add-ready'),
                    label: l10n.phoneImportAddReady(count: ready.length),
                    loading: adding,
                    onPressed: locked
                        ? null
                        : () => unawaited(_add(context, live)),
                  ),
                ),
        ),
      );
    },
  );

  static String _noticeText(AppLocalizations l10n, PhoneImportNotice notice) =>
      switch (notice) {
        PhoneImportNotice.cancelled => l10n.phoneImportCancelled,
        PhoneImportNotice.denied => l10n.phoneImportDenied,
        PhoneImportNotice.unavailable => l10n.phoneImportPickerUnavailable,
        PhoneImportNotice.failed => l10n.phoneImportPickerFailed,
        PhoneImportNotice.tooMany => l10n.phoneImportPickerLimit,
        PhoneImportNotice.reviewLimit => l10n.phoneImportReviewLimit(
          count: PhoneImportController.limit,
        ),
        PhoneImportNotice.empty => l10n.phoneImportEmptySelection,
        PhoneImportNotice.alreadyAdded => l10n.phoneImportAlreadyAdded,
      };

  /// Adds [entry], or everyone ready. The first time for a wedding it says
  /// who will see them and asks.
  Future<void> _add(
    BuildContext context,
    PhoneImportSubmissionController live, [
    PhoneImportEntry? entry,
  ]) async {
    if (!controller.sharingAgreed) {
      final l10n = context.l10n;
      final agreed = await showCatchConfirmDialog(
        context: context,
        copy: catchDialogCopy(l10n),
        title: l10n.phoneImportConsentTitle(wedding: weddingName),
        message: l10n.phoneImportConsent,
        confirmLabel: l10n.phoneImportAddToGuestList,
      );
      if (agreed != true) return;
      controller.agreeToShare();
    }
    final added = await live.add(entry?.id);
    if (added > 0) onAdded?.call(added);
  }

  Future<void> _retry(PhoneImportSubmissionController live) async {
    final added = await live.retry();
    if (added > 0) onAdded?.call(added);
  }

  Future<void> _open(BuildContext context, PhoneImportEntry entry) async {
    final live = submission;
    final add = await showCatchBottomSheet<bool>(
      context: context,
      builder: (context) => PhoneImportPersonSheet(
        controller: controller,
        entryId: entry.id,
        canAdd: live != null,
      ),
    );
    // Someone started without a name and left that way was not wanted.
    if (controller.entry(entry.id) case final left?
        when left.source == PhoneImportEntrySource.manualHouseholdMember &&
            left.displayName.trim().isEmpty) {
      controller.remove(entry.id);
    }
    if (add == true && live != null && context.mounted) {
      await _add(context, live, entry);
    }
  }

  void _addMember(BuildContext context) {
    final id = controller.addHouseholdMember(name: '');
    if (id == null) return;
    unawaited(_open(context, controller.entry(id)!));
  }

  Future<void> _discard(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: l10n.phoneImportDiscardTitle(count: controller.entries.length),
      message: l10n.phoneImportDiscardMessage,
      confirmLabel: l10n.phoneImportDiscardConfirm,
      danger: true,
    );
    if (confirmed == true) controller.discard();
  }
}
