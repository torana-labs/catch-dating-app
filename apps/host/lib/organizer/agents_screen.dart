import 'dart:async';

import 'package:catch_host_app/organizer/agents_body.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_tags.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Ends one agent's access. One runs at a time.
final organizerAgentDisconnectMutation = Mutation<void>();

/// The outside AI agents connected to one organizer: who connected each and
/// when it was last active, and Disconnect. Connecting one starts in the
/// agent itself, so the empty screen gives the address to add there.
class OrganizerAgentsScreen extends ConsumerStatefulWidget {
  const OrganizerAgentsScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  ConsumerState<OrganizerAgentsScreen> createState() =>
      _OrganizerAgentsScreenState();
}

class _OrganizerAgentsScreenState extends ConsumerState<OrganizerAgentsScreen> {
  static final _address = Brand.webUri('/mcp').toString();

  /// Connections ended here, hidden while the list is read again.
  final _ended = <String>{};

  /// From the tap on Disconnect until its answer, the question included.
  bool _asking = false;
  String? _disconnectingId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.initialOrganizerId),
    );
    final organizer = read.scope?.organizer;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [organizerAgentDisconnectMutation],
      errorContext: AppErrorContext.organizer,
    );
    final Widget body;
    if (organizer == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      final provider = agentConnectionsProvider(organizer.id);
      final value = catchAsyncStateFromAsyncValue(ref.watch(provider));
      final agents = value.value;
      final error = value.error;
      if (agents != null) {
        body = OrganizerAgentsBody(
          state: OrganizerAgentsState(
            agents: [
              for (final agent in agents)
                if (!_ended.contains(agent.id)) agent,
            ],
            now: ref.watch(appClockProvider).now(),
            disconnectingId: _disconnectingId,
          ),
          address: _address,
          onDisconnect: (agent) => unawaited(_disconnect(organizer.id, agent)),
          onCopyAddress: () => unawaited(_copyAddress()),
        );
      } else if (error != null && !value.isLoading) {
        body = CatchLocalizedErrorState(
          error,
          context: AppErrorContext.organizer,
          onRetry: () => ref.invalidate(provider),
        );
      } else {
        body = const CatchPageBody(child: CatchLoadingIndicator());
      }
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-agents-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerAgentsTitle,
          back: CatchTopBarBack(
            label: l10n.hostOrganizerBack,
            onPressed: _close,
          ),
        ),
        body: body,
      ),
    );
  }

  void _close() => context.goNamed(
    Routes.hostOrganizerScreen.name,
    queryParameters: {
      'organizerId': ?widget.initialOrganizerId,
      'tab': 'settings',
    },
  );

  Future<void> _disconnect(String organizerId, AgentConnection agent) async {
    if (_asking) return;
    _asking = true;
    try {
      final l10n = context.l10n;
      final name = organizerAgentName(l10n, agent);
      final confirmed = await showCatchConfirmDialog(
        copy: catchDialogCopy(l10n),
        context: context,
        title: l10n.hostOrganizerAgentsDisconnectTitle(agent: name),
        message: l10n.hostOrganizerAgentsDisconnectBody,
        confirmLabel: l10n.hostOrganizerAgentsDisconnect,
        cancelLabel: l10n.hostOrganizerAgentsKeep,
        danger: true,
      );
      if (confirmed != true || !mounted) return;
      setState(() => _disconnectingId = agent.id);
      await organizerAgentDisconnectMutation.run(ref, (tx) async {
        final tags = tx.get(cacheTagsProvider);
        await tx
            .get(agentConnectionsRepositoryProvider)
            .disconnect(organizerId: organizerId, connectionId: agent.id);
        _ended.add(agent.id);
        tags.invalidate({OrganizerTags.connectedAgents(organizerId)});
      });
      if (!mounted) return;
      showCatchNotice(
        context,
        l10n.hostOrganizerAgentsDisconnected(agent: name),
      );
    } on Object {
      // The mutation listener shows the error; the agent stays to retry.
    } finally {
      _asking = false;
      if (mounted) setState(() => _disconnectingId = null);
    }
  }

  Future<void> _copyAddress() async {
    try {
      await ref.read(clipboardControllerProvider).copyText(_address);
      if (mounted) {
        showCatchNotice(context, context.l10n.hostOrganizerAgentsAddressCopied);
      }
    } on Object catch (error) {
      if (mounted) showCatchNoticeError(context, error);
    }
  }
}
