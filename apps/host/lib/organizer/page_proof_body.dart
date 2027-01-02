import 'package:catch_host_app/organizer/page_proof_controller.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the proof sheet shows at one step: the ways that work for this page,
/// then the code, where it stands and what to do with it.
class OrganizerPageProofBody extends StatelessWidget {
  const OrganizerPageProofBody({
    super.key,
    required this.state,
    required this.onStart,
    required this.onCopy,
    this.starting,
    this.copyFailure,
  });

  final OrganizerPageProofState state;
  final ValueChanged<OrganizerProofMethod> onStart;
  final ValueChanged<String> onCopy;

  /// The way just picked, while its code is made.
  final OrganizerProofMethod? starting;

  /// Why the code could not be copied.
  final Object? copyFailure;

  /// Both ways to choose from, for the outlines while they load.
  static final sample = OrganizerPageProofState(
    ways: OrganizerProofOptions(
      catchInstagramHandle: null,
      options: [
        for (final method in OrganizerProofMethod.values)
          OrganizerProofOption(
            method: method,
            target: CatchSkeleton.sampleRecordTitle,
          ),
      ],
    ),
  );

  static final _scheme = RegExp(r'^https?://');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final attempt = state.attempt;
    return CatchStack(
      children: [
        if (attempt == null)
          if (state.ways.options.isEmpty)
            CatchNotice.inline(
              body: l10n.hostPageProofUnavailable(email: Brand.supportEmail),
              tone: CatchNoticeTone.neutral,
            )
          else
            CatchSection(
              children: [
                for (final way in state.ways.options)
                  CatchLinkRow(
                    key: ValueKey<String>('page-proof-${way.method.name}'),
                    title: switch (way.method) {
                      OrganizerProofMethod.instagramMessage =>
                        l10n.hostPageProofInstagram,
                      OrganizerProofMethod.lumaDescription =>
                        l10n.hostPageProofLuma,
                    },
                    support: switch (way.method) {
                      OrganizerProofMethod.instagramMessage =>
                        l10n.hostPageProofInstagramNote(
                          account: way.target,
                          brandAccount: state.catchInstagramHandle ?? '',
                        ),
                      OrganizerProofMethod.lumaDescription =>
                        l10n.hostPageProofLumaNote(
                          calendar: way.target.replaceFirst(_scheme, ''),
                        ),
                    },
                    busy: state.pending && way.method == starting,
                    onTap: () {
                      if (!state.pending) onStart(way.method);
                    },
                  ),
              ],
            )
        else ...[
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
                    leading: CatchIcon(CatchIcons.copy),
                    onPressed: () => onCopy(attempt.proofText),
                  ),
                ],
              ),
            ),
          if (copyFailure case final error? when !state.ended)
            CatchLocalizedErrorBanner(error),
          CatchNotice.inline(
            key: const ValueKey<String>('page-proof-status'),
            body: _status(l10n, attempt),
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
        ],
        if (state.failed)
          CatchNotice.inline(
            body: l10n.hostPageProofFailed,
            tone: CatchNoticeTone.warning,
          ),
      ],
    );
  }

  /// What the owner should know now: what we wait for, or why the last try
  /// did not count.
  String _status(AppLocalizations l10n, OrganizerProofAttempt attempt) =>
      switch ((state.progress.status, state.progress.rejection)) {
        (OrganizerProofStatus.expired, _) => l10n.hostPageProofExpired,
        (OrganizerProofStatus.closed, _) => l10n.hostPageProofClosed,
        (_, OrganizerProofRejection.wrongSender) =>
          l10n.hostPageProofWrongAccount(account: attempt.target),
        (_, OrganizerProofRejection.pageUnavailable) =>
          l10n.hostPageProofLumaUnreadable,
        (_, OrganizerProofRejection.codeNotFound) =>
          l10n.hostPageProofLumaMissing,
        _ => switch (attempt.method) {
          OrganizerProofMethod.instagramMessage => l10n.hostPageProofWaiting,
          OrganizerProofMethod.lumaDescription => l10n.hostPageProofLumaWaiting,
        },
      };
}
