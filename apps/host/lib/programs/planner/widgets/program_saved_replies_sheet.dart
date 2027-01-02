import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    final ready = [
      for (final readyMade in hostProgramReadyReplies(l10n))
        if (!names.contains(readyMade.$1)) readyMade,
    ];
    return CatchSheet.sections(
      [
        if (replies == null)
          if (error case final error?)
            CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('host-programme-saved-replies-error'),
              title: context.l10n.hostProgramRepliesFailed,
              onRetry: onRetry,
            )
          else
            CatchSkeleton.content(
              child: CatchSection(
                children: [
                  for (var index = 0; index < 3; index++)
                    CatchLinkRow(
                      title: CatchSkeleton.sampleRecordTitle,
                      support: CatchSkeleton.sampleRecordTitle,
                      onTap: () {},
                    ),
                ],
              ),
            )
        else ...[
          CatchSection(
            empty: l10n.hostProgramSavedRepliesEmpty,
            children: [
              for (final reply in replies)
                CatchLinkRow(
                  key: ValueKey<String>(
                    'host-programme-saved-reply-${reply.cannedReplyId}',
                  ),
                  title: reply.label,
                  support: reply.textFor(null),
                  onTap: () => onOpen(reply),
                ),
            ],
          ),
          if (ready.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramSavedRepliesReady,
              footer: CatchText(
                l10n.hostProgramSavedRepliesReadyNote,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
              children: [
                for (final readyMade in ready)
                  CatchLinkRow(
                    title: readyMade.$1,
                    support: readyMade.$2,
                    onTap: () => onNew(readyMade),
                  ),
              ],
            ),
        ],
      ],
      key: const ValueKey<String>('host-programme-saved-replies-sheet'),
      title: l10n.hostProgramSavedReplies,
      subtitle: l10n.hostProgramSavedRepliesNote,
      primary: replies == null
          ? null
          : CatchDockAction(
              key: const ValueKey<String>('host-programme-saved-reply-new'),
              label: l10n.hostProgramSavedReplyNew,
              icon: CatchIcons.add,
              onPressed: () => onNew(null),
            ),
    );
  }
}
