import 'dart:async';

import 'package:catch_host_app/organizer/page_proof_controller.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Proving that the Instagram or Luma page this one was filled from is the
/// owner's, which publishing waits for. Closes with true once it is proven.
class OrganizerPageProofSheet extends ConsumerWidget {
  const OrganizerPageProofSheet({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    return OrganizerPageProofView(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onStart: (method) => unawaited(controller.start(method)),
      onCheck: () => unawaited(controller.check()),
      onChooseAgain: controller.chooseAgain,
      onCopy: (code) => unawaited(copy(context, code)),
      onOpenInstagram: (handle) => unawaited(openInstagram(context, handle)),
    );
  }
}

/// The sheet at one step: the ways that work for this page, then the code,
/// where it stands and what to do with it. Its buttons stay in reach while
/// the steps scroll.
class OrganizerPageProofView extends StatelessWidget {
  const OrganizerPageProofView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.onStart,
    required this.onCheck,
    required this.onChooseAgain,
    required this.onCopy,
    required this.onOpenInstagram,
  });

  final AsyncValue<OrganizerPageProofState> value;
  final VoidCallback onRetry;
  final ValueChanged<OrganizerProofMethod> onStart;
  final VoidCallback onCheck;
  final VoidCallback onChooseAgain;
  final ValueChanged<String> onCopy;
  final ValueChanged<String> onOpenInstagram;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = value.asData?.value;
    final attempt = state?.attempt;
    return CatchSheet.standard(
      title: l10n.hostPageProofTitle,
      subtitle: l10n.hostPageProofBody,
      pinFooter: true,
      footer: state == null || attempt == null
          ? null
          : _actions(l10n, state, attempt),
      child: CatchAsyncBoundary<OrganizerPageProofState>(
        value: value,
        onRetry: onRetry,
        errorContext: AppErrorContext.organizer,
        builder: (context, state) => CatchStack(
          children: [
            ...switch (state.attempt) {
              final attempt? => _code(l10n, state, attempt),
              null => [_choices(l10n, state)],
            },
            if (state.failed)
              CatchNotice.inline(
                body: l10n.hostPageProofFailed,
                tone: CatchNoticeTone.warning,
              ),
          ],
        ),
      ),
    );
  }

  Widget _choices(AppLocalizations l10n, OrganizerPageProofState state) {
    final ways = state.ways;
    if (ways.options.isEmpty) {
      return CatchNotice.inline(
        body: l10n.hostPageProofUnavailable(email: Brand.supportEmail),
        tone: CatchNoticeTone.neutral,
      );
    }
    return CatchSection(
      children: [
        for (final way in ways.options)
          CatchIndexRow(
            key: ValueKey<String>('page-proof-${way.method.name}'),
            title: switch (way.method) {
              OrganizerProofMethod.instagramMessage =>
                l10n.hostPageProofInstagram,
              OrganizerProofMethod.lumaDescription => l10n.hostPageProofLuma,
            },
            subtitle: switch (way.method) {
              OrganizerProofMethod.instagramMessage =>
                l10n.hostPageProofInstagramNote(
                  account: way.target,
                  brandAccount: ways.catchInstagramHandle ?? '',
                ),
              OrganizerProofMethod.lumaDescription =>
                l10n.hostPageProofLumaNote(
                  calendar: way.target.replaceFirst(_scheme, ''),
                ),
            },
            chevron: true,
            onTap: state.pending ? null : () => onStart(way.method),
          ),
      ],
    );
  }

  List<Widget> _code(
    AppLocalizations l10n,
    OrganizerPageProofState state,
    OrganizerProofAttempt attempt,
  ) => [
    if (!state.ended)
      CatchSurface(
        child: CatchStack(
          direction: CatchStackDirection.row,
          justify: CatchStackJustify.between,
          align: CatchStackAlign.center,
          children: [
            Expanded(
              child: CatchStack(
                gap: CatchStackGap.g2,
                children: [
                  CatchText(
                    l10n.hostPageProofCodeLabel,
                    variant: CatchTextVariant.labelKicker,
                    tone: CatchTextTone.secondary,
                  ),
                  CatchText(
                    attempt.proofText,
                    variant: CatchTextVariant.titleRow,
                    numeric: true,
                  ),
                ],
              ),
            ),
            CatchButton(
              key: const ValueKey<String>('page-proof-copy'),
              label: l10n.hostPageProofCopy,
              variant: CatchButtonVariant.secondary,
              size: CatchButtonSize.sm,
              leading: CatchIcon(CatchIcons.copy),
              onPressed: () => onCopy(attempt.proofText),
            ),
          ],
        ),
      ),
    CatchNotice.inline(
      key: const ValueKey<String>('page-proof-status'),
      body: _status(l10n, state, attempt),
      tone: state.ended || state.progress.rejection != null
          ? CatchNoticeTone.warning
          : CatchNoticeTone.neutral,
    ),
    if (!state.ended)
      CatchStepList(
        steps: [
          for (final step in switch (attempt.method) {
            OrganizerProofMethod.instagramMessage => [
              l10n.hostPageProofInstagramOpen(account: attempt.target),
              l10n.hostPageProofInstagramSend(
                brandAccount: state.catchInstagramHandle ?? '',
              ),
              l10n.hostPageProofInstagramReturn,
            ],
            OrganizerProofMethod.lumaDescription => [
              l10n.hostPageProofLumaOpen,
              l10n.hostPageProofLumaPaste,
              l10n.hostPageProofLumaReturn,
            ],
          })
            CatchStepRowData(title: step),
        ],
      ),
  ];

  /// What the owner should know now: what we wait for, or why the last try
  /// did not count.
  String _status(
    AppLocalizations l10n,
    OrganizerPageProofState state,
    OrganizerProofAttempt attempt,
  ) => switch ((state.progress.status, state.progress.rejection)) {
    (OrganizerProofStatus.expired, _) => l10n.hostPageProofExpired,
    (OrganizerProofStatus.closed, _) => l10n.hostPageProofClosed,
    (_, OrganizerProofRejection.wrongSender) => l10n.hostPageProofWrongAccount(
      account: attempt.target,
    ),
    (_, OrganizerProofRejection.pageUnavailable) =>
      l10n.hostPageProofLumaUnreadable,
    (_, OrganizerProofRejection.codeNotFound) => l10n.hostPageProofLumaMissing,
    _ => switch (attempt.method) {
      OrganizerProofMethod.instagramMessage => l10n.hostPageProofWaiting,
      OrganizerProofMethod.lumaDescription => l10n.hostPageProofLumaWaiting,
    },
  };

  /// The next thing to do, over the way back to the other choices.
  Widget? _actions(
    AppLocalizations l10n,
    OrganizerPageProofState state,
    OrganizerProofAttempt attempt,
  ) {
    void restart() => onStart(attempt.method);
    final account = state.catchInstagramHandle;
    final (name, label, action) = state.ended
        ? ('new-code', l10n.hostPageProofNewCode, restart)
        : attempt.method == OrganizerProofMethod.lumaDescription
        ? ('check', l10n.hostPageProofCheckLuma, onCheck)
        : state.failed
        ? ('check-again', l10n.hostPageProofCheckAgain, restart)
        : account == null
        ? (null, null, null)
        : (
            'open-instagram',
            l10n.hostPageProofOpenInstagram,
            () => onOpenInstagram(account),
          );
    final buttons = [
      if (name != null && label != null)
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
    return buttons.isEmpty
        ? null
        : CatchStack(gap: CatchStackGap.g8, children: buttons);
  }

  static final _scheme = RegExp(r'^https?://');
}
