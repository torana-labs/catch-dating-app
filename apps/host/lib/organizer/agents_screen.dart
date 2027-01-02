import 'dart:async';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/organizer/agents_body.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_tags.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Ends one agent's access.
final organizerAgentDisconnectMutation = Mutation<void>();

/// Answers one request from an agent.
final organizerAgentAnswerMutation =
    Mutation<({AgentApprovalResult result, AgentApproval approval})>();

/// The outside AI agents connected to one organizer: who connected each and
/// when it was last active, what it did, and Disconnect. What the member's
/// own agents ask them to approve comes first, whichever organizer it is for.
/// Connecting one starts in the agent itself, so the empty screen gives the
/// address to add there.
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

  /// The connections being ended.
  final _disconnecting = <String>{};

  /// Requests answered here, hidden while the list is read again.
  final _over = <String>{};

  /// New versions of requests that changed before they were approved, until
  /// the list is read again.
  final _changed = <String, AgentApproval>{};

  /// The answers on their way, and how the last ones ended, by the request.
  final _answering = <String, AgentApprovalDecision>{};
  final _answers = <String, OrganizerAgentAnswer>{};

  /// What did not go through, each where it was pressed and until its next
  /// try.
  final _disconnectErrors = <String, String>{};
  String? _unopenedPlan;
  String? _copyError;

  String _words(Object error) => appErrorMessage(
    writeFailure(error),
    l10n: context.l10n,
    context: AppErrorContext.organizer,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.initialOrganizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final Widget body;
    if (scope == null || organizer == null) {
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
      final signedIn = catchAsyncStateFromAsyncValue(
        ref.watch(authenticatedSessionProvider),
      );
      final session = signedIn.value;
      final requests = session == null ? null : agentApprovalsProvider(session);
      final approvals = requests == null
          ? null
          : catchAsyncStateFromAsyncValue(ref.watch(requests));
      if (requests != null) {
        ref.listen(requests, (_, next) {
          // Only a list the server just sent replaces them; a failed read
          // still carries the old one.
          if (next is AsyncData && !next.isLoading) _changed.clear();
        });
      }
      final limits = catchAsyncStateFromAsyncValue(
        ref.watch(watchOrganizerAccessProvider(organizer.id)),
      );
      final access = limits.value;
      final asked = approvals?.value;
      final askedFailed =
          asked == null &&
          (signedIn.hasError || (approvals?.hasError ?? false));
      // All are read at once, so nothing pops in over the agents. Limits that
      // can't be read only go unsaid: the server applies them either way.
      final ready =
          agents != null &&
          (asked != null || askedFailed) &&
          (access != null || limits.hasError);
      body = OrganizerAgentsBody(
        data: ready
            ? CatchData.ready(
                OrganizerAgentsState(
                  agents: [
                    for (final agent in agents)
                      if (!_ended.contains(agent.id)) agent,
                  ],
                  now: ref.watch(appClockProvider).now(),
                  disconnecting: _disconnecting,
                  disconnectErrors: _disconnectErrors,
                  unopenedPlan: _unopenedPlan,
                  copyError: _copyError,
                  limits: access == null
                      ? null
                      : OrganizerAgentLimits(
                          organizer: organizer,
                          access: access,
                          uid: scope.uid,
                        ),
                  approvals: OrganizerAgentApprovalsState(
                    approvals: [
                      for (final approval in asked ?? const <AgentApproval>[])
                        if (!_over.contains(approval.id))
                          _changed[approval.id] ?? approval,
                    ],
                    failed: askedFailed,
                    answering: _answering,
                    answers: [..._answers.values],
                  ),
                ),
              )
            : error != null && !value.isLoading
            ? catchDataFailed(
                context,
                error,
                failed: l10n.hostOrganizerAgentsReadFailed,
                errorContext: AppErrorContext.organizer,
                onRetry: () => ref.invalidate(provider),
              )
            : const CatchData.loading(),
        address: _address,
        onDecide: (approval, decision) =>
            unawaited(_decide(approval, decision)),
        onReviewPlan: (eventId) => unawaited(_reviewPlan(eventId)),
        onRetryApprovals: () =>
            ref.invalidate(requests ?? authenticatedSessionProvider),
        onActivity: (agent) => context.pushNamed(
          Routes.hostOrganizerScreen.name,
          queryParameters: {
            'organizerId': organizer.id,
            'tab': 'agents',
            'agentId': agent.id,
          },
        ),
        onDisconnect: (agent) => unawaited(_disconnect(organizer.id, agent)),
        onChangeAccess: (host) => context.pushNamed(
          Routes.hostOrganizerHostAgentsScreen.name,
          pathParameters: {'hostId': host.uid},
          queryParameters: {'organizerId': organizer.id},
        ),
        onCopyAddress: () => unawaited(_copyAddress()),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-agents-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerAgentsTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }

  Future<void> _disconnect(String organizerId, AgentConnection agent) async {
    if (_disconnecting.contains(agent.id)) return;
    final l10n = context.l10n;
    final name = organizerAgentName(l10n, agent.agentName);
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.hostOrganizerAgentsDisconnectTitle(agent: name),
      message: l10n.hostOrganizerAgentsDisconnectBody,
      confirmLabel: l10n.hostOrganizerAgentsDisconnect,
      cancelLabel: l10n.hostOrganizerAgentsKeep,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _disconnecting.add(agent.id);
      _disconnectErrors.remove(agent.id);
    });
    try {
      await organizerAgentDisconnectMutation.run(ref, (tx) async {
        final tags = tx.get(cacheTagsProvider);
        await tx
            .get(agentConnectionsRepositoryProvider)
            .disconnect(organizerId: organizerId, connectionId: agent.id);
        _ended.add(agent.id);
        // Its requests end with it.
        tags.invalidate({
          OrganizerTags.connectedAgents(organizerId),
          OrganizerTags.agentApprovals,
        });
      });
      if (!mounted) return;
      showCatchNotice(
        context,
        l10n.hostOrganizerAgentsDisconnected(agent: name),
      );
    } on Object catch (error) {
      // The agent stays to retry.
      if (mounted) {
        setState(() => _disconnectErrors[agent.id] = _words(error));
      }
    } finally {
      _disconnecting.remove(agent.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _decide(
    AgentApproval approval,
    AgentApprovalDecision decision,
  ) async {
    if (_answering.containsKey(approval.id)) return;
    setState(() {
      // How another ended stays while it may still be news.
      if (_answering.isEmpty) _answers.clear();
      _answers.remove(approval.id);
      _answering[approval.id] = decision;
    });
    OrganizerAgentAnswer answer;
    try {
      final (:result, approval: after) = await organizerAgentAnswerMutation.run(
        ref,
        (tx) async {
          final tags = tx.get(cacheTagsProvider);
          try {
            return await tx
                .get(agentConnectionsRepositoryProvider)
                .decide(approval, decision);
          } finally {
            // Also after a failure: the server may have started on it.
            tags.invalidate({OrganizerTags.agentApprovals});
          }
        },
      );
      if (result == AgentApprovalResult.changed) {
        _changed[approval.id] = after;
      } else {
        _over.add(approval.id);
      }
      answer = OrganizerAgentAnswer(
        switch (result) {
          AgentApprovalResult.approved => OrganizerAgentAnswerKind.approved,
          AgentApprovalResult.declined => OrganizerAgentAnswerKind.declined,
          AgentApprovalResult.changed => OrganizerAgentAnswerKind.changed,
        },
        headline: after.headline,
        lines: after.lines,
      );
    } on AppException catch (error) {
      final gone = error.code == AgentApprovalErrorCodes.gone;
      if (gone) _over.add(approval.id);
      answer = gone
          ? const OrganizerAgentAnswer(OrganizerAgentAnswerKind.gone)
          : error.code == AgentApprovalErrorCodes.refused
          ? OrganizerAgentAnswer(
              OrganizerAgentAnswerKind.refused,
              headline: error.message,
            )
          : const OrganizerAgentAnswer(OrganizerAgentAnswerKind.unconfirmed);
    } on Object {
      answer = const OrganizerAgentAnswer(OrganizerAgentAnswerKind.unconfirmed);
    }
    if (!mounted) return;
    setState(() {
      _answering.remove(approval.id);
      _answers[approval.id] = answer;
    });
  }

  /// The plan's own page on the website, where it can be changed too.
  Future<void> _reviewPlan(String eventId) async {
    setState(() => _unopenedPlan = null);
    var opened = false;
    try {
      // provider-graph: ownership-widget-async:_OrganizerAgentsScreenState._reviewPlan:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opening the plan through the platform link controller; the widget holds only why the last try failed, to say so until the next one.
      opened = await ref
          .read(externalLinkControllerProvider)
          .openExternal(
            AppConfig.publicSiteUrl.replace(
              path: '/host/events/review/',
              queryParameters: {'eventId': eventId},
            ),
          );
    } on Object {
      // The request says that it did not open.
    }
    if (!opened && mounted) setState(() => _unopenedPlan = eventId);
  }

  Future<void> _copyAddress() async {
    setState(() => _copyError = null);
    try {
      // provider-graph: ownership-widget-async:_OrganizerAgentsScreenState._copyAddress:await:clipboardControllerProvider.copyText watch CAT156 -- Copying through the platform clipboard controller; the widget holds only why the last try failed, to say so until the next one.
      await ref.read(clipboardControllerProvider).copyText(_address);
      if (mounted) {
        showCatchNotice(context, context.l10n.hostOrganizerAgentsAddressCopied);
      }
    } on Object catch (error) {
      if (mounted) setState(() => _copyError = _words(error));
    }
  }
}
