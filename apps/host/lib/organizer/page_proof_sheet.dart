import 'dart:async';

import 'package:catch_host_app/organizer/page_proof_body.dart';
import 'package:catch_host_app/organizer/page_proof_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Proving that the Instagram or Luma page this one was filled from is the
/// owner's, which publishing waits for: the ways that work for this page, then
/// a code and what to do with it. Closes with true once it is proven.
class OrganizerPageProofSheet extends ConsumerWidget {
  const OrganizerPageProofSheet({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = organizerPageProofControllerProvider(organizerId);
    final controller = ref.read(provider.notifier);

    Future<void> copy(BuildContext context, String code) async {
      try {
        await ref.read(clipboardControllerProvider).copyText(code);
        if (context.mounted) {
          showCatchNotice(
            context,
            context.l10n.hostPageProofCopied,
            tone: CatchNoticeTone.success,
          );
        }
      } on Object catch (error) {
        if (context.mounted) showCatchNoticeError(context, error);
      }
    }

    Future<void> openInstagram(BuildContext context, String handle) async {
      var opened = false;
      try {
        opened = await ref
            .read(externalLinkControllerProvider)
            .openExternal(Uri.https('ig.me', '/m/$handle'));
      } on Object {
        // The notice below is the visible result of a failed launch.
      }
      if (!opened && context.mounted) {
        showCatchNotice(
          context,
          context.l10n.safetySettingsScreenExternalLinkOpenFailed,
        );
      }
    }

    ref.listen(provider, (previous, next) {
      if (next.asData?.value.verified ?? false) {
        Navigator.of(context).pop(true);
      }
    });
    final value = ref.watch(provider);
    final state = catchAsyncStateFromAsyncValue(value).value;
    final actions = _actions(
      l10n,
      state,
      onStart: (method) => unawaited(controller.start(method)),
      onCheck: () => unawaited(controller.check()),
      onChooseAgain: controller.chooseAgain,
      onOpenInstagram: (handle) => unawaited(openInstagram(context, handle)),
    );
    return CatchSheet.standard(
      title: l10n.hostPageProofTitle,
      subtitle: l10n.hostPageProofBody,
      // The buttons stay in reach while the steps scroll.
      pinFooter: true,
      footer: actions.isEmpty
          ? null
          : CatchStack(gap: CatchStackGap.g8, children: actions),
      child: CatchAsyncBoundary<OrganizerPageProofState>(
        value: value,
        onRetry: () => ref.invalidate(provider),
        errorContext: AppErrorContext.organizer,
        loadingBuilder: (context) => const CatchSection.loading(),
        errorBuilder: (context, _, _, onRetry) => CatchSection.failed(
          message: l10n.loadFailedYourPage,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: onRetry,
        ),
        builder: (context, state) => OrganizerPageProofBody(
          state: state,
          onStart: (method) => unawaited(controller.start(method)),
          onCopy: (code) => unawaited(copy(context, code)),
        ),
      ),
    );
  }

  /// The next thing to do, over the way back to the other choices.
  List<CatchButton> _actions(
    AppLocalizations l10n,
    OrganizerPageProofState? state, {
    required ValueChanged<OrganizerProofMethod> onStart,
    required VoidCallback onCheck,
    required VoidCallback onChooseAgain,
    required ValueChanged<String> onOpenInstagram,
  }) {
    final attempt = state?.attempt;
    if (state == null || attempt == null) return const [];
    void restart() => onStart(attempt.method);
    final account = state.catchInstagramHandle;
    final (name, label, action) = state.ended
        ? ('new-code', l10n.hostPageProofNewCode, restart)
        : attempt.method == OrganizerProofMethod.lumaDescription
        ? ('check', l10n.hostPageProofCheckLuma, onCheck)
        : state.failed || account == null
        ? ('check-again', l10n.hostPageProofCheckAgain, restart)
        : (
            'open-instagram',
            l10n.hostPageProofOpenInstagram,
            () => onOpenInstagram(account),
          );
    return [
      CatchButton.sheet(
        key: ValueKey<String>('page-proof-$name'),
        role: CatchButtonEmphasis.commit,
        label: label,
        status: state.pending
            ? CatchButtonStatus.loading
            : CatchButtonStatus.idle,
        onPressed: state.pending ? null : action,
      ),
      if (state.ways.options.length > 1)
        CatchButton.sheet(
          key: const ValueKey<String>('page-proof-other-way'),
          role: CatchButtonEmphasis.alternative,
          label: l10n.hostPageProofOtherWay,
          onPressed: state.pending ? null : onChooseAgain,
        ),
    ];
  }
}
