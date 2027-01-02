import 'dart:async';

import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_submission_controller.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_people_section.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_person_sheet.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_progress_section.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_saved_review_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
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
      final lost = live?.phase == PhoneImportSubmissionPhase.recovery;
      final ready = controller.ready;
      final onAdd = live == null
          ? null
          : (PhoneImportEntry entry) => unawaited(_add(context, live, entry));
      final unanswered = live != null && live.canRetry;
      // Who the button below adds: not those already going one by one.
      final free = live?.addingAll ?? false
          ? ready.length
          : ready.where((entry) => !controller.sending(entry)).length;
      final docked = live != null && !lost && (unanswered || free > 0);
      final nobody = !lost && !unanswered && controller.total == 0;
      final failed = switch (live?.error) {
        null => null,
        final error => CatchNotice.inline(
          key: const ValueKey<String>('phone-import-error'),
          tone: CatchNoticeTone.danger,
          body: appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.event,
          ),
        ),
      };
      final notice = switch (controller.notice) {
        null => null,
        final notice => Semantics(
          liveRegion: true,
          child: CatchNotice.inline(
            key: const ValueKey<String>('phone-import-notice'),
            body: _noticeText(l10n, notice),
          ),
        ),
      };
      final notices = [if (!docked) ?failed, ?notice];
      return CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('phone-import-review-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            kicker: weddingName,
            title: l10n.phoneImportTitle,
            back: live == null ? null : const CatchTopBarBack(),
            // With nobody picked yet the page's own button is the way in.
            button: nobody || lost || unanswered
                ? null
                : CatchTopBarAction(
                    key: const ValueKey<String>('phone-import-pick'),
                    label: l10n.phoneImportPick,
                    icon: CatchIcons.add,
                    onPressed: controller.pickContacts,
                    status: controller.picking
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                  ),
          ),
          body: CatchDataBody<PhoneImportController>(
            lane: CatchPageBodySize.reading,
            header: notices.isEmpty ? null : CatchStack(children: notices),
            data: nobody
                ? CatchData.empty(
                    CatchEmptyState(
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
                          onPressed: controller.pickContacts,
                        ),
                        CatchButton(
                          key: const ValueKey<String>(
                            'phone-import-add-member',
                          ),
                          label: l10n.phoneImportAddMember,
                          variant: CatchButtonVariant.secondary,
                          onPressed: () => _addMember(context),
                        ),
                      ],
                    ),
                  )
                : lost
                ? CatchData.failed(
                    CatchErrorState(
                      key: const ValueKey<String>('phone-import-lost'),
                      title: l10n.phoneImportRecoveryTitle,
                      message: l10n.phoneImportRecoveryMessage,
                      retryLabel: l10n.phoneImportReload,
                      onRetry: onReloadSaved,
                    ),
                  )
                : CatchData.ready(controller),
            sample: controller,
            sectionsBuilder: (controller) => [
              if (unanswered) ...[
                CatchNotice.inline(
                  key: const ValueKey<String>('phone-import-unanswered'),
                  tone: CatchNoticeTone.warning,
                  title: l10n.phoneImportRetryTitle,
                  body: l10n.phoneImportRetryMessage,
                ),
                PhoneImportSavedReviewSection(batch: live.batch!),
              ] else ...[
                PhoneImportProgressSection(controller: controller),
                for (final (key, title, people) in [
                  ('ready', l10n.phoneImportReady, ready),
                  (
                    'choose',
                    l10n.phoneImportChooseANumber,
                    controller.toChoose,
                  ),
                  ('fix', l10n.phoneImportNeedsFix, controller.toFix),
                ])
                  if (people.isNotEmpty)
                    PhoneImportPeopleSection(
                      key: ValueKey<String>('phone-import-$key'),
                      title: title,
                      entries: people,
                      controller: controller,
                      onOpen: (entry) => _open(context, entry),
                      onAdd: onAdd,
                    ),
                CatchButton(
                  key: const ValueKey<String>('phone-import-add-member'),
                  label: l10n.phoneImportAddMember,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () => _addMember(context),
                  fullWidth: true,
                ),
                if (controller.here.isNotEmpty)
                  CatchSection(
                    children: [
                      CatchLinkRow(
                        key: const ValueKey<String>('phone-import-discard'),
                        title: l10n.phoneImportDiscard,
                        destructive: true,
                        onTap: () => _discard(context),
                      ),
                    ],
                  ),
              ],
            ],
          ),
          dock: switch (live) {
            null => null,
            _ when unanswered => CatchDock(
              placement: CatchDockPlacement.bar,
              header: failed,
              primary: CatchDockAction(
                key: const ValueKey<String>('phone-import-retry'),
                label: l10n.phoneImportRetry,
                loading: live.checking,
                onPressed: () => unawaited(_retry(live)),
              ),
              secondary: CatchDockAction(
                key: const ValueKey<String>('phone-import-dismiss'),
                label: l10n.phoneImportDismiss,
                loading: live.dismissing,
                onPressed: () => unawaited(live.dismissPending()),
              ),
            ),
            _ when !docked => null,
            _ => CatchDock(
              placement: CatchDockPlacement.bar,
              header: failed,
              primary: CatchDockAction(
                key: const ValueKey<String>('phone-import-add-ready'),
                label: l10n.phoneImportAddReady(count: free),
                loading: live.addingAll,
                onPressed: () => unawaited(_add(context, live)),
              ),
              footer: CatchText(
                l10n.phoneImportNoMessage,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ),
          },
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
    final people = {for (final entry in controller.here) entry.id};
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.phoneImportDiscardTitle(count: people.length),
      message: l10n.phoneImportDiscardMessage,
      confirmLabel: l10n.phoneImportDiscardConfirm,
      danger: true,
    );
    if (confirmed == true) controller.discard(people);
  }
}
