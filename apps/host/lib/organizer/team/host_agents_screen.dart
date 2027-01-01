import 'dart:async';

import 'package:catch_host_app/organizer/agents_body.dart';
import 'package:catch_host_app/organizer/team/access_section.dart';
import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_host_app/organizer/team/host_agents_state.dart';
import 'package:catch_host_app/organizer/team/host_team_management_controller.dart';
import 'package:catch_host_app/organizer/team/permission_copy.dart';
import 'package:catch_host_app/organizer/team/team_host_scope.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// How much of one host's access their AI agents get, for the owner to
/// change: the same as the host, a chosen part of it, or nothing.
class OrganizerHostAgentsScreen extends StatelessWidget {
  const OrganizerHostAgentsScreen({
    super.key,
    required this.organizerId,
    required this.hostId,
  });

  final String organizerId;
  final String hostId;

  @override
  Widget build(BuildContext context) => OrganizerTeamHostScope(
    organizerId: organizerId,
    hostId: hostId,
    builder: (context, organizer, host, access) => OrganizerHostAgentsForm(
      key: ValueKey<String>('organizer-host-agents-$hostId'),
      organizer: organizer,
      host: host,
      access: access,
    ),
  );
}

/// The limit on one host's agents, and the agents they connected.
class OrganizerHostAgentsForm extends ConsumerStatefulWidget {
  const OrganizerHostAgentsForm({
    super.key,
    required this.organizer,
    required this.host,
    required this.access,
  });

  final Organizer organizer;
  final OrganizerHostProfile host;
  final OrganizerAccess access;

  @override
  ConsumerState<OrganizerHostAgentsForm> createState() =>
      _OrganizerHostAgentsFormState();
}

class _OrganizerHostAgentsFormState
    extends ConsumerState<OrganizerHostAgentsForm> {
  /// The choice as the owner left it; null until it moves.
  HostAgentsState? _picked;
  bool _failed = false;
  bool _saving = false;

  HostAgentsState get _stored => HostAgentsState.stored(
    can: widget.access.hostCan(widget.host.uid),
    limit: widget.access.agentLimit(widget.host.uid),
  );

  void _pick(HostAgentsState next) => setState(() {
    _picked = next;
    _failed = false;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = organizerFirstName(widget.host.displayName);
    final state = _picked ?? _stored;
    final changed = state != _stored;
    final offered = HostAgentsState.offered(state.can);
    return OrganizerAccessScope(
      unsaved: changed && !_saving,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-organizer-host-agents-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.hostOrganizerAgentLimitTitle(name: name),
            kicker: l10n.hostOrganizerTeamTitle,
            back: CatchTopBarBack(label: l10n.hostOrganizerBack),
          ),
          dock: CatchDock(
            header: _failed
                ? CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: l10n.hostOrganizerAccessFailed,
                  )
                : null,
            primary: CatchDockAction(
              key: const ValueKey<String>('organizer-agents-save'),
              label: l10n.hostOrganizerAccessSave,
              loading: _saving,
              onPressed: changed && !_saving
                  ? () => unawaited(_save(state))
                  : null,
            ),
          ),
          body: CatchPageBody.screen(
            children: [
              CatchStack(
                children: [
                  CatchChoiceInput<AgentLimit>.described(
                    values: state.choices,
                    selected: {state.limit},
                    contract: CatchContractConstraints
                        .setOrganizerHostPermissionsCallablePayloadAgentPermissions,
                    itemKeyBuilder: (value) =>
                        ValueKey<String>('agent-limit-${value.name}'),
                    itemLabelBuilder: (value) => switch (value) {
                      AgentLimit.same => l10n.hostOrganizerAgentLimitSame(
                        name: name,
                      ),
                      AgentLimit.limited => l10n.hostOrganizerAgentLimitLimited,
                      AgentLimit.off => l10n.hostOrganizerAgentLimitOff,
                    },
                    itemSubtitleBuilder: (value) => switch (value) {
                      AgentLimit.same => l10n.hostOrganizerAgentLimitSameDetail(
                        name: name,
                      ),
                      AgentLimit.limited =>
                        l10n.hostOrganizerAgentLimitLimitedDetail(name: name),
                      AgentLimit.off => l10n.hostOrganizerAgentLimitOffDetail,
                    },
                    onChanged: _saving
                        ? null
                        : (value) => _pick(state.choose(value.single)),
                  ),
                  OrganizerAccessText(
                    offered.isEmpty
                        ? l10n.hostOrganizerAgentLimitNothingNote(name: name)
                        : switch (state.limit) {
                            AgentLimit.off =>
                              l10n.hostOrganizerAgentLimitOffNote(name: name),
                            AgentLimit.limited when state.on.isEmpty =>
                              l10n.hostOrganizerAgentLimitEmptyNote,
                            _ => l10n.hostOrganizerAgentLimitNote,
                          },
                  ),
                ],
              ),
              if (state.limit == AgentLimit.limited)
                for (final (title, permissions) in [
                  (
                    l10n.hostOrganizerAgentLimitEventsGroup,
                    const [
                      OrganizerPermission.events,
                      OrganizerPermission.door,
                    ],
                  ),
                  (
                    l10n.hostOrganizerAccessGuestsGroup,
                    const [
                      OrganizerPermission.guests,
                      OrganizerPermission.contacts,
                      OrganizerPermission.messages,
                    ],
                  ),
                  (
                    l10n.hostOrganizerAccessMoneyGroup,
                    const [
                      OrganizerPermission.sales,
                      OrganizerPermission.money,
                    ],
                  ),
                ])
                  if (permissions.any(offered.contains))
                    OrganizerAccessSection(
                      title: title,
                      permissions: [
                        for (final permission in permissions)
                          if (offered.contains(permission)) permission,
                      ],
                      on: state.on,
                      detailOf: (permission) =>
                          permission.agentLimitDetail(l10n, name: name),
                      onChanged: _saving
                          ? null
                          : (on) => _pick(state.turnOn(on)),
                    ),
              OrganizerHostAgentsSection(
                organizerId: widget.organizer.id,
                hostId: widget.host.uid,
                name: name,
                onAgent: _saving
                    ? null
                    : (agent) => unawaited(_openActivity(agent, changed)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openActivity(AgentConnection agent, bool unsaved) async {
    if (unsaved) {
      if (!await confirmOrganizerAccessLeave(context) || !mounted) return;
      setState(() => _picked = null);
    }
    await context.pushNamed(
      Routes.hostOrganizerScreen.name,
      queryParameters: {
        'organizerId': widget.organizer.id,
        'tab': 'agents',
        'agentId': agent.id,
      },
    );
  }

  Future<void> _save(HostAgentsState state) async {
    if (_saving) return;
    final l10n = context.l10n;
    final name = organizerFirstName(widget.host.displayName);
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await HostTeamManagementController.setHostPermissionsMutation.run(
        ref,
        (tx) => tx
            .get(hostTeamManagementControllerProvider.notifier)
            .setHostPermissions(
              organizerId: widget.organizer.id,
              uid: widget.host.uid,
              permissions: state.can,
              agentPermissions: state.toSave,
            ),
      );
      if (!mounted) return;
      showCatchNotice(context, l10n.hostOrganizerAgentLimitSaved(name: name));
      hostWorkspaceDone(context);
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

/// The agents one host connected. Shows nothing while they load, or when the
/// server can't say whose each one is.
class OrganizerHostAgentsSection extends ConsumerWidget {
  const OrganizerHostAgentsSection({
    super.key,
    required this.organizerId,
    required this.hostId,
    required this.name,
    required this.onAgent,
  });

  final String organizerId;
  final String hostId;
  final String name;

  /// Opens what an agent did; null while saving.
  final ValueChanged<AgentConnection>? onAgent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onAgent = this.onAgent;
    final l10n = context.l10n;
    final provider = agentConnectionsProvider(organizerId);
    final value = catchAsyncStateFromAsyncValue(ref.watch(provider));
    final agents = value.value;
    if (agents == null) {
      return value.hasError && !value.isLoading
          ? CatchNotice.inline(
              title: l10n.hostOrganizerAgentLimitListFailed(name: name),
              body: l10n.hostOrganizerAgentLimitListFailedBody,
              actions: [
                CatchNoticeAction(
                  label: l10n.sharedActionTryAgain,
                  onPressed: () => ref.invalidate(provider),
                ),
              ],
            )
          : const SizedBox.shrink();
    }
    if (agents.any((agent) => agent.memberUid == null)) {
      return const SizedBox.shrink();
    }
    final theirs = [
      for (final agent in agents)
        if (agent.memberUid == hostId) agent,
    ];
    if (theirs.isEmpty) {
      return OrganizerAccessText(l10n.hostOrganizerAgentLimitNone(name: name));
    }
    final now = ref.watch(appClockProvider).now();
    return CatchSection(
      title: l10n.hostOrganizerAgentLimitConnected(name: name),
      children: [
        for (final agent in theirs)
          CatchIndexRow(
            key: ValueKey<String>('host-agent-${agent.id}'),
            title: organizerAgentName(l10n, agent.agentName),
            titleMaxLines: 2,
            subtitle: organizerAgentLastActive(context, agent, now),
            end: const CatchRowEnd.opens(),
            onTap: onAgent == null ? null : () => onAgent(agent),
          ),
      ],
    );
  }
}
