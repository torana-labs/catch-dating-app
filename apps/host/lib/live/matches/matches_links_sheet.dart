import 'dart:async';

import 'package:catch_host_app/events/access/host_event_staff_controller.dart';
import 'package:catch_host_app/events/access/host_event_staff_grant_sheet.dart';
import 'package:catch_host_app/live/matches/matches_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The big screen's private link, on only while the host wants it, and for a
/// judged event the judges: adding one by phone number and the page they
/// give marks on.
class HostMatchesLinksSheet extends ConsumerStatefulWidget {
  const HostMatchesLinksSheet({
    super.key,
    required this.eventId,
    required this.judged,
  });

  final String eventId;
  final bool judged;

  static final judgeMutation = Mutation<void>();

  @override
  ConsumerState<HostMatchesLinksSheet> createState() =>
      _HostMatchesLinksSheetState();
}

class _HostMatchesLinksSheetState extends ConsumerState<HostMatchesLinksSheet> {
  String get _eventId => widget.eventId;

  @override
  Widget build(BuildContext context) {
    final judged = widget.judged;
    final l10n = context.l10n;
    final link = catchAsyncStateFromAsyncValue(
      ref.watch(eventScreenLinkProvider(_eventId)),
    );
    final token = link.value;
    final changing = ref
        .watch(HostMatchesCommands.screenLinkMutation)
        .isPending;
    final adding = ref.watch(HostMatchesLinksSheet.judgeMutation).isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostMatchesCommands.screenLinkMutation,
        HostMatchesLinksSheet.judgeMutation,
      ],
      errorContext: AppErrorContext.event,
    );
    return CatchSheet.standard(
      title: judged ? l10n.hostMatchesShareTitle : l10n.hostMatchesScreen,
      child: CatchStack(
        gap: CatchStackGap.g20,
        children: [
          if (link.error case final error?)
            CatchLocalizedErrorBanner(
              error,
              context: AppErrorContext.event,
              onRetry: () => ref.invalidate(eventScreenLinkProvider(_eventId)),
            ),
          CatchSection(
            children: [
              CatchIndexRow(
                title: l10n.hostMatchesScreen,
                body: l10n.hostMatchesScreenOff,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('host-matches-screen'),
                    value: token != null,
                    semanticLabel: l10n.hostMatchesScreen,
                    contractExemption:
                        'The server turns the link on and off, not a field.',
                    onChanged: link.isLoading || link.hasError || changing
                        ? null
                        : (on) => unawaited(_setScreen(on)),
                  ),
                ),
              ),
              if (token != null)
                CatchIndexRow(
                  key: const ValueKey<String>('host-matches-screen-copy'),
                  title: l10n.hostMatchesScreenCopy,
                  titleMaxLines: 2,
                  icon: CatchIcons.link,
                  onTap: () => unawaited(
                    _copy(
                      AppDeepLinks.eventScreen(eventId: _eventId, token: token),
                      l10n.hostMatchesScreenCopied,
                    ),
                  ),
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
          if (judged)
            CatchSection(
              children: [
                CatchIndexRow(
                  key: const ValueKey<String>('host-matches-judge-add'),
                  title: l10n.hostMatchesJudges,
                  body: l10n.hostMatchesJudgesBody,
                  icon: CatchIcons.addPerson,
                  onTap: adding ? null : () => unawaited(_addJudge()),
                  end: const CatchRowEnd.opens(),
                ),
                CatchIndexRow(
                  key: const ValueKey<String>('host-matches-judge-copy'),
                  title: l10n.hostMatchesJudgeCopy,
                  titleMaxLines: 2,
                  icon: CatchIcons.link,
                  onTap: () => unawaited(_copyJudge()),
                  end: const CatchRowEnd.none(),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _setScreen(bool on) async {
    try {
      await HostMatchesCommands.screenLinkMutation.run(
        ref,
        (tx) => tx
            .get(hostMatchesCommandsProvider.notifier)
            .setScreenLink(_eventId, on: on),
      );
    } on Object {
      // The mutation's error shows as a notice.
    }
  }

  Future<void> _addJudge() async {
    final judge = await showCatchBottomSheet<HostEventStaffGrantInput>(
      context: context,
      builder: (_) => const HostEventStaffGrantSheet(judge: true),
    );
    if (judge == null || !mounted) return;
    try {
      await HostMatchesLinksSheet.judgeMutation.run(
        ref,
        (tx) => tx
            .get(hostEventStaffControllerProvider)
            .grant(
              eventId: _eventId,
              phoneNumber: judge.phoneNumber,
              window: judge.window,
              role: HostEventStaffRole.judge,
            ),
      );
    } on Object {
      // The mutation's error shows as a notice.
      return;
    }
    if (mounted) await _copyJudge();
  }

  Future<void> _copyJudge() => _copy(
    AppDeepLinks.eventJudge(_eventId),
    context.l10n.hostMatchesJudgeCopied,
  );

  Future<void> _copy(Uri link, String copied) async {
    try {
      await ref.read(clipboardControllerProvider).copyText(link.toString());
      if (mounted) {
        showCatchNotice(context, copied, tone: CatchNoticeTone.success);
      }
    } on Object catch (error) {
      if (mounted) showCatchNoticeError(context, error);
    }
  }
}
