import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_settings_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_settings_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_settings.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Uses the actual runtime's settings slot and only discloses current groups.
class EventRehearsalSettingsSection extends ConsumerWidget {
  const EventRehearsalSettingsSection({
    super.key,
    required this.sessionId,
    required this.review,
  });
  final String sessionId;
  final RehearsalSettingsReview review;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final state = ref.watch(
      eventRehearsalSettingsControllerProvider(sessionId),
    );
    final pending =
        state is RehearsalSettingsForm &&
        {
          EventAssistancePhase.submitting,
          EventAssistancePhase.retryRequired,
        }.contains(state.phase);
    void open(String? groupId) {
      final query = eventRehearsalAssistanceProvider(sessionId);
      if (!pending) {
        ref
            .read(eventRehearsalSettingsControllerProvider(sessionId).notifier)
            .close();
        if (ref.read(query.exists)) ref.read(query.notifier).reload();
      }
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) =>
            EventRehearsalSettingsSheet(sessionId: sessionId, groupId: groupId),
      );
    }

    return CatchSection(
      title: l.eventAssistanceLateJoinSettings,
      children: [
        if (pending)
          CatchLinkRow(
            key: const ValueKey('practice.pendingSettings'),
            title: l.eventAssistanceRuntimePending,
            onTap: () => open(null),
          ),
        CatchLinkRow(
          key: const ValueKey('practice.openRuntime'),
          title: l.eventAssistanceRuntimeTitle,
          support: l.eventAssistanceRuntimeCustomize,
          onTap: () => open(null),
        ),
        CatchLinkRow(
          key: const ValueKey('practice.openRule'),
          title: l.eventAssistanceLateJoinTitle,
          support: l.eventAssistanceLateJoinEntryBody,
          onTap: () => open('event:whole'),
        ),
        for (final group in review.groups.values)
          if (group.id != 'event:whole')
            CatchLinkRow(
              key: ValueKey('practice.group.${group.id}'),
              title: group.label,
              support: l.eventAssistanceLateJoinGroupOverrides,
              onTap: () => open(group.id),
            ),
      ],
    );
  }
}
