import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_setting_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_settings.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_editor.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_runtime_scope.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A compact event default with group overrides disclosed only on request.
class EventAssistanceLiveSettingsSection extends ConsumerWidget {
  const EventAssistanceLiveSettingsSection({super.key, required this.event});
  final Event event;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final runtimeScope = EventAssistanceRuntimeScope(
      organizerId: event.organizerId,
      eventId: event.id,
    );
    final runtimeState = ref.watch(
      eventAssistanceRuntimeEditorProvider(runtimeScope),
    );
    final runtimePending =
        runtimeState is AssistanceRuntimeForm &&
        {
          EventAssistancePhase.submitting,
          EventAssistancePhase.retryRequired,
        }.contains(runtimeState.phase);
    final route = event.eventFormat.routePlan;
    final groups = route?.groupStrategy == RouteGroupStrategy.paceGroups
        ? route!.paceGroups
        : const <RoutePaceGroup>[];
    final pending = ref
        .watch(eventAssistancePendingSettingsProvider)
        .where(
          (s) => s.eventId == event.id && s.organizerId == event.organizerId,
        );
    String groupLabel(String id) => id == 'event:whole'
        ? l10n.eventAssistanceLateJoinEveryone
        : groups.where((g) => g.id == id).firstOrNull?.label ??
              l10n.eventAssistanceLateJoinPreviousGroup;
    void open(String groupId) {
      final scope = EventAssistanceGroupScope(
        organizerId: event.organizerId,
        eventId: event.id,
        groupId: groupId,
      );
      final query = eventAssistanceLateJoinSettingProvider(scope);
      if (ref.read(query.exists)) ref.read(query.notifier).reload();
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => EventAssistanceLateJoinSheet(
          scope: scope,
          groupLabel: groupLabel(groupId),
        ),
      );
    }

    return CatchSection(
      title: l10n.eventAssistanceLateJoinSettings,
      children: [
        CatchLinkRow(
          key: const ValueKey('runtime.open'),
          title: runtimePending
              ? l10n.eventAssistanceRuntimePending
              : l10n.eventAssistanceRuntimeTitle,
          support: runtimePending
              ? l10n.eventAssistanceRuntimeTitle
              : l10n.eventAssistanceRuntimeCustomize,
          onTap: () {
            final query = eventAssistanceRuntimeProvider(runtimeScope);
            if (ref.read(query.exists)) ref.read(query.notifier).reload();
            showCatchBottomSheet<void>(
              context: context,
              builder: (_) => EventAssistanceRuntimeSheet(scope: runtimeScope),
            );
          },
        ),
        for (final scope in pending)
          CatchLinkRow(
            key: ValueKey('lateJoin.pending.${scope.groupId}'),
            title: l10n.eventAssistanceLateJoinPending,
            support: groupLabel(scope.groupId),
            onTap: () => open(scope.groupId),
          ),
        CatchLinkRow(
          key: const ValueKey('lateJoin.open'),
          title: l10n.eventAssistanceLateJoinTitle,
          support: l10n.eventAssistanceLateJoinEntryBody,
          onTap: () => open('event:whole'),
        ),
        for (final group in groups)
          CatchLinkRow(
            key: ValueKey('lateJoin.group.${group.id}'),
            title: group.label,
            support: l10n.eventAssistanceLateJoinGroupOverrides,
            onTap: () => open(group.id),
          ),
      ],
    );
  }
}
