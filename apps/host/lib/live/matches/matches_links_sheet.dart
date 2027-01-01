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
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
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

  /// Why the last copy did not reach the clipboard.
  Object? _copyError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final link = catchAsyncStateFromAsyncValue(
      ref.watch(eventScreenLinkProvider(_eventId)),
    );
    final token = link.value;
    final screen = ref.watch(HostMatchesCommands.screenLinkMutation);
    final judge = ref.watch(HostMatchesLinksSheet.judgeMutation);
    keepNewestMutationFailure(ref, [
      HostMatchesCommands.screenLinkMutation,
      HostMatchesLinksSheet.judgeMutation,
    ]);
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            if (link.error ?? failedMutationError(screen) case final error?)
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.event,
                onRetry: link.error == null
                    ? null
                    : () => ref.invalidate(eventScreenLinkProvider(_eventId)),
              ),
            CatchSettingRow(
              key: const ValueKey<String>('host-matches-screen'),
              title: l10n.hostMatchesScreen,
              support: l10n.hostMatchesScreenOff,
              value: token != null,
              contractExemption:
                  'The server turns the link on and off, not a field.',
              onChanged: link.isLoading || link.hasError || screen.isPending
                  ? null
                  : _setScreen,
            ),
            if (token != null)
              CatchFactRow(
                label: l10n.hostMatchesScreenLink,
                value: null,
                action: CatchRowEndAction(
                  key: const ValueKey<String>('host-matches-screen-copy'),
                  label: l10n.hostFormsShareCopy,
                  semanticLabel: l10n.hostMatchesScreenCopy,
                  onPressed: () => unawaited(
                    _copy(
                      AppDeepLinks.eventScreen(eventId: _eventId, token: token),
                      l10n.hostMatchesScreenCopied,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (widget.judged)
          CatchSection(
            children: [
              if (failedMutationError(judge) case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                ),
              CatchLinkRow(
                key: const ValueKey<String>('host-matches-judge-add'),
                title: l10n.hostMatchesJudges,
                support: l10n.hostMatchesJudgesBody,
                busy: judge.isPending,
                // The spinner alone does not stop a second tap on a row.
                onTap: judge.isPending ? null : () => unawaited(_addJudge()),
              ),
              CatchFactRow(
                label: l10n.hostMatchesJudgeLink,
                value: null,
                action: CatchRowEndAction(
                  key: const ValueKey<String>('host-matches-judge-copy'),
                  label: l10n.hostFormsShareCopy,
                  semanticLabel: l10n.hostMatchesJudgeCopy,
                  onPressed: () => unawaited(_copyJudge()),
                ),
              ),
            ],
          ),
      ],
      title: widget.judged
          ? l10n.hostMatchesShareTitle
          : l10n.hostMatchesScreen,
      secondary: CatchDockAction(
        label: l10n.coreCatchFieldLabelDone,
        onPressed: () => Navigator.of(context).pop(),
      ),
      error: switch (_copyError) {
        null => null,
        final error => appErrorMessage(error, l10n: l10n),
      },
    );
  }

  void _setScreen(bool on) => HostMatchesCommands.screenLinkMutation
      .run(
        ref,
        (tx) => tx
            .get(hostMatchesCommandsProvider.notifier)
            .setScreenLink(_eventId, on: on),
      )
      .ignore();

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
      // It is said over the row.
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
      // provider-graph: ownership-widget-async:_HostMatchesLinksSheetState._copy:await:clipboardControllerProvider.copyText watch CAT156 -- Copies a link through the platform's clipboard controller. The sheet keeps only why that failed, until the next try.
      await ref.read(clipboardControllerProvider).copyText(link.toString());
      if (!mounted) return;
      setState(() => _copyError = null);
      showCatchNotice(context, copied, tone: CatchNoticeTone.success);
    } on Object catch (error) {
      if (mounted) setState(() => _copyError = error);
    }
  }
}
