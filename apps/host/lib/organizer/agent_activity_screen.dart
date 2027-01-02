import 'dart:async';

import 'package:catch_host_app/organizer/agent_activity_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Reads the next page of an agent's activity. One runs at a time.
final organizerAgentActivityMoreMutation = Mutation<void>();

/// What one connected agent did in the last 30 days, opened from its row in
/// Connected agents. The server shows it to the member who connected the
/// agent and to the organizer's owner.
class OrganizerAgentActivityScreen extends ConsumerWidget {
  const OrganizerAgentActivityScreen({
    super.key,
    required this.connectionId,
    this.initialOrganizerId,
  });

  final String connectionId;
  final String? initialOrganizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: initialOrganizerId),
    );
    final organizer = read.scope?.organizer;
    String? name;
    final Widget body;
    if (organizer == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      // The bar says "Activity" until the agent's name is read, or when it
      // can't be.
      final agents = catchAsyncStateFromAsyncValue(
        ref.watch(agentConnectionsProvider(organizer.id)),
      ).value;
      name = agents
          ?.where((agent) => agent.id == connectionId)
          .firstOrNull
          ?.agentName;
      final provider = agentActivityProvider(
        organizerId: organizer.id,
        connectionId: connectionId,
      );
      final value = catchAsyncStateFromAsyncValue(ref.watch(provider));
      final log = value.value;
      final error = value.error;
      final more = ref.watch(organizerAgentActivityMoreMutation(connectionId));
      body = OrganizerAgentActivityBody(
        data: log != null
            ? CatchData.ready(log)
            : error != null && !value.isLoading
            ? catchDataFailed(
                context,
                error,
                failed: l10n.hostOrganizerAgentActivityReadFailed,
                errorContext: AppErrorContext.organizer,
                onRetry: () => ref.invalidate(provider),
              )
            : const CatchData.loading(),
        loadingMore: more.isPending,
        moreError: more.hasError
            ? mutationErrorMessage(
                more,
                l10n: l10n,
                context: AppErrorContext.organizer,
              )
            : null,
        onMore: () => unawaited(
          organizerAgentActivityMoreMutation(connectionId)
              .run(ref, (tx) => tx.get(provider.notifier).loadMore())
              // The row says why and stays, from the mutation.
              .catchError((Object _) {}),
        ),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-agent-activity-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: name ?? l10n.hostOrganizerAgentsActivityTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }
}
