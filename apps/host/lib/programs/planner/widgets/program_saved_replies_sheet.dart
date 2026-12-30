import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The replies a planner can start from, as (name, text).
List<(String, String)> hostProgramReadyReplies(AppLocalizations l10n) => [
  (l10n.hostProgramReadyReplyChecking, l10n.hostProgramReadyReplyCheckingText),
  (l10n.hostProgramReadyReplyFlight, l10n.hostProgramReadyReplyFlightText),
  (l10n.hostProgramReadyReplyId, l10n.hostProgramReadyReplyIdText),
  (l10n.hostProgramReadyReplyDress, l10n.hostProgramReadyReplyDressText),
  (l10n.hostProgramReadyReplyThanks, l10n.hostProgramReadyReplyThanksText),
];

/// A program's saved replies: open one to change it, write a new one, or start
/// from a ready-made one.
class HostProgramSavedRepliesSheet extends StatelessWidget {
  const HostProgramSavedRepliesSheet({
    super.key,
    required this.replies,
    required this.onOpen,
    required this.onNew,
    required this.onRetry,
    this.error,
  });

  /// Null until they load.
  final List<ProgramCannedReply>? replies;

  /// Why the replies could not be read, when [replies] is null.
  final Object? error;

  final ValueChanged<ProgramCannedReply> onOpen;

  /// Writes a new reply, starting from a ready-made (name, text) or empty.
  final ValueChanged<(String, String)?> onNew;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final replies = this.replies;
    final names = {
      for (final reply in replies ?? const <ProgramCannedReply>[]) reply.label,
    };
    final filled = CatchFilled.of(replies ?? const <ProgramCannedReply>[]);
    final ready = CatchFilled.of([
      for (final readyMade in hostProgramReadyReplies(l10n))
        if (!names.contains(readyMade.$1)) readyMade,
    ]);
    final readyMadeSection = ready == null
        ? null
        : CatchSection(
            title: l10n.hostProgramSavedRepliesReady,
            note: l10n.hostProgramSavedRepliesReadyNote,
            children: [
              for (final readyMade in ready)
                CatchIndexRow(
                  title: readyMade.$1,
                  subtitle: readyMade.$2,
                  end: const CatchRowEnd.opens(),
                  onTap: () => onNew(readyMade),
                ),
            ],
          );
    return CatchSheet.standard(
      key: const ValueKey<String>('host-programme-saved-replies-sheet'),
      title: l10n.hostProgramSavedReplies,
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          CatchText(
            l10n.hostProgramSavedRepliesNote,
            tone: CatchTextTone.secondary,
          ),
          if (replies == null)
            if (error case final error?)
              CatchLocalizedErrorState(
                error,
                key: const ValueKey<String>(
                  'host-programme-saved-replies-error',
                ),
                title: l10n.loadFailedSavedReplies,
                onRetry: onRetry,
              )
            else
              const CatchSkeleton.page(CatchSkeletonBlock.rows)
          else if (filled == null)
            CatchEmptyState.because(
              CatchEmptyReason.firstUse(
                title: l10n.emptySavedRepliesTitle,
                action: CatchEmptyAction(
                  key: const ValueKey<String>('host-programme-saved-reply-new'),
                  label: l10n.emptySavedRepliesAction,
                  onPressed: () => onNew(null),
                ),
              ),
              icon: CatchIcons.chat,
              next: [?readyMadeSection],
            )
          else ...[
            CatchSection(
              children: [
                for (final reply in filled)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-programme-saved-reply-${reply.cannedReplyId}',
                    ),
                    title: reply.label,
                    subtitle: reply.textFor(null),
                    end: const CatchRowEnd.opens(),
                    onTap: () => onOpen(reply),
                  ),
              ],
            ),
            CatchButton(
              key: const ValueKey<String>('host-programme-saved-reply-new'),
              label: l10n.hostProgramSavedReplyNew,
              variant: CatchButtonVariant.secondary,
              leading: CatchIcon(CatchIcons.add),
              fullWidth: true,
              onPressed: () => onNew(null),
            ),
            ?readyMadeSection,
          ],
        ],
      ),
    );
  }
}
