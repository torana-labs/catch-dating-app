import 'dart:async';

import 'package:catch_host_app/organizer/team/access_section.dart';
import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_host_app/organizer/team/host_team_management_controller.dart';
import 'package:catch_host_app/organizer/team/team_host_scope.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What one host can do, for the owner to change: quick picks, a switch for
/// each permission, their agents, and handing over or removing them. The
/// switches apply together on Save.
class OrganizerHostAccessScreen extends StatelessWidget {
  const OrganizerHostAccessScreen({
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
    builder: (context, organizer, host, access) => OrganizerHostAccessForm(
      key: ValueKey<String>('organizer-host-access-$hostId'),
      organizer: organizer,
      host: host,
      access: access,
    ),
  );
}

/// The switches for one host, saved together, and handing over or removing.
class OrganizerHostAccessForm extends ConsumerStatefulWidget {
  const OrganizerHostAccessForm({
    super.key,
    required this.organizer,
    required this.host,
    required this.access,
  });

  final Organizer organizer;
  final OrganizerHostProfile host;
  final OrganizerAccess access;

  @override
  ConsumerState<OrganizerHostAccessForm> createState() =>
      _OrganizerHostAccessFormState();
}

class _OrganizerHostAccessFormState
    extends ConsumerState<OrganizerHostAccessForm> {
  /// The switches as the owner left them; null until one moves.
  Set<OrganizerPermission>? _picked;
  bool _failed = false;

  /// From the tap on Save until its answer, the question included.
  bool _saving = false;

  /// By host, so one on its way for someone else never shows here.
  Mutation<void> get _removal =>
      HostTeamManagementController.removeHostMutation(widget.host.uid);
  Mutation<void> get _handover =>
      HostTeamManagementController.transferOwnershipMutation(widget.host.uid);

  Set<OrganizerPermission> get _stored =>
      widget.access.hostCan(widget.host.uid);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final host = widget.host;
    final name = organizerFirstName(host.displayName);
    final can = _picked ?? _stored;
    final changed = !setEquals(can, _stored);
    final removal = ref.watch(_removal);
    final handover = ref.watch(_handover);
    keepNewestMutationFailure(ref, [_removal, _handover]);
    final busy = _saving || removal.isPending || handover.isPending;
    return OrganizerAccessScope(
      unsaved: changed && !busy,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-organizer-host-access-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.hostOrganizerAccessTitle(name: name),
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
              key: const ValueKey<String>('organizer-access-save'),
              label: l10n.hostOrganizerAccessSave,
              loading: _saving,
              // Until the owner has chosen, saving also says "this is right".
              onPressed: changed || widget.access.isUnchecked
                  ? () => unawaited(_save(can))
                  : null,
            ),
          ),
          // Nothing else changes while one change is on its way.
          body: AbsorbPointer(
            absorbing: busy,
            child: CatchPageBody.sections([
              if (widget.access.isUnchecked)
                CatchNotice.inline(
                  title: l10n.hostOrganizerAccessCheckTitle(name: name),
                  body: l10n.hostOrganizerAccessCheckBody,
                ),
              ...organizerAccessSections(
                context,
                can: can,
                onChanged: (next) => setState(() {
                  _picked = next;
                  _failed = false;
                }),
              ),
              CatchSection(
                title: l10n.hostOrganizerAgentLimitGroup,
                children: [
                  CatchLinkRow(
                    key: const ValueKey<String>('organizer-access-agents'),
                    title: l10n.hostOrganizerAgentsTitle,
                    support: switch (AgentLimit.of(
                      widget.access.agentLimit(host.uid),
                    )) {
                      AgentLimit.same => l10n.hostOrganizerAgentLimitSame(
                        name: name,
                      ),
                      AgentLimit.limited => l10n.hostOrganizerAgentLimitLimited,
                      AgentLimit.off => l10n.hostOrganizerAgentLimitOff,
                    },
                    onTap: () => unawaited(_openAgents(changed)),
                  ),
                ],
              ),
              CatchSection(
                title: host.displayName,
                children: [
                  if (failedMutationError(handover) case final error?)
                    CatchLocalizedErrorBanner(
                      error,
                      context: AppErrorContext.organizer,
                    ),
                  CatchLinkRow(
                    key: const ValueKey<String>('organizer-access-make-owner'),
                    title: l10n.hostOrganizerTeamMakeOwner,
                    support: l10n.hostOrganizerAccessMakeOwnerDetail,
                    busy: handover.isPending,
                    onTap: () => unawaited(_makeOwner()),
                  ),
                  if (failedMutationError(removal) case final error?)
                    CatchLocalizedErrorBanner(
                      error,
                      context: AppErrorContext.organizer,
                    ),
                  CatchLinkRow(
                    key: const ValueKey<String>('organizer-access-remove'),
                    title: l10n.hostOrganizerAccessRemove,
                    support: l10n.hostOrganizerAccessRemoveDetail,
                    destructive: true,
                    busy: removal.isPending,
                    onTap: () => unawaited(_remove()),
                  ),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _save(Set<OrganizerPermission> can) async {
    // The button stands outside the body, which takes no taps meanwhile.
    if (_saving ||
        ref.read(_removal).isPending ||
        ref.read(_handover).isPending) {
      return;
    }
    final l10n = context.l10n;
    final name = organizerFirstName(widget.host.displayName);
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      if (!await confirmOrganizerMoneyAccess(
        context,
        name: name,
        before: _stored,
        after: can,
      )) {
        return;
      }
      if (!mounted) return;
      await HostTeamManagementController.setHostPermissionsMutation.run(
        ref,
        (tx) => tx
            .get(hostTeamManagementControllerProvider.notifier)
            .setHostPermissions(
              organizerId: widget.organizer.id,
              uid: widget.host.uid,
              permissions: can,
              agentPermissions: widget.access.agentLimit(widget.host.uid),
            ),
      );
      if (!mounted) return;
      showCatchNotice(context, l10n.hostOrganizerAccessSaved(name: name));
      hostWorkspaceDone(context);
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// The agents screen starts from what is saved, so moved switches are
  /// saved or dropped first.
  Future<void> _openAgents(bool unsaved) async {
    if (unsaved) {
      if (!await confirmOrganizerAccessLeave(context) || !mounted) return;
      setState(() => _picked = null);
    }
    await context.pushNamed(
      Routes.hostOrganizerHostAgentsScreen.name,
      pathParameters: {'hostId': widget.host.uid},
      queryParameters: {'organizerId': widget.organizer.id},
    );
  }

  Future<void> _makeOwner() async {
    final l10n = context.l10n;
    final host = widget.host;
    if (!await _confirm(
      title: l10n.hostOrganizerTeamMakeOwnerTitle(name: host.displayName),
      message: l10n.hostOrganizerTeamMakeOwnerBody,
      confirmLabel: l10n.hostOrganizerTeamMakeOwner,
    )) {
      return;
    }
    await _leaveAfter(
      () => _handover.run(
        ref,
        (tx) => tx
            .get(hostTeamManagementControllerProvider.notifier)
            .transferOwnership(organizerId: widget.organizer.id, uid: host.uid),
      ),
      l10n.hostsHostTeamManagementSectionSuccessmessageOwnershipTransferredToDisplayname(
        displayName: host.displayName,
      ),
    );
  }

  Future<void> _remove() async {
    final l10n = context.l10n;
    final host = widget.host;
    if (!await _confirm(
      title: l10n.hostOrganizerTeamRemoveTitle(name: host.displayName),
      message: l10n.hostOrganizerTeamRemoveBody,
      confirmLabel: l10n.hostOrganizerTeamRemove,
    )) {
      return;
    }
    await _leaveAfter(
      () => _removal.run(
        ref,
        (tx) => tx
            .get(hostTeamManagementControllerProvider.notifier)
            .removeHost(organizerId: widget.organizer.id, uid: host.uid),
      ),
      l10n.hostsHostTeamManagementSectionSuccessmessageDisplaynameRemoved(
        displayName: host.displayName,
      ),
    );
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: l10n.hostOrganizerCancel,
      danger: true,
    );
    return confirmed == true && mounted;
  }

  /// Runs a change that ends this host's screen, then goes back to the team.
  Future<void> _leaveAfter(Future<void> Function() change, String done) async {
    final navigator = Navigator.of(context);
    try {
      await change();
    } on Object {
      // The page says why over the row, from the mutation.
      return;
    }
    if (!mounted) return;
    showCatchNotice(context, done);
    navigator.pop();
  }
}
