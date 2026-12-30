import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/team_body.dart';
import 'package:catch_host_app/organizer/team_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's team: who is on it and, for the owner, what each host can
/// do. Inviting someone and changing a host each have a screen of their own.
class OrganizerTeamScreen extends ConsumerWidget {
  const OrganizerTeamScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final isOwner = scope?.isOwner ?? false;
    void invite(String organizerId) => context.goNamed(
      Routes.hostOrganizerInviteScreen.name,
      queryParameters: {'organizerId': organizerId},
    );
    // Until there is somebody, the page itself offers to invite them.
    var invites = false;
    final Widget body;
    if (scope == null || organizer == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        errorTitle: l10n.loadFailedYourTeam,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      final access = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(watchOrganizerAccessProvider(organizer.id)),
            )
          : null;
      final state = OrganizerTeamState(
        organizer: organizer,
        currentUid: scope.uid,
        access: access?.value,
        accessFailed: access != null && access.value == null && access.hasError,
      );
      invites = isOwner && !state.alone;
      body = access != null && access.value == null && !access.hasError
          ? const CatchPageBody.screen(
              child: CatchSkeleton.page(CatchSkeletonBlock.rows),
            )
          : OrganizerTeamBody(
              state: state,
              onInvite: () => invite(organizer.id),
              onRetryAccess: () => ref
                  .read(hostOrganizerReadActionsProvider)
                  .retryAccess(organizer.id),
              onHost: (host) => context.goNamed(
                Routes.hostOrganizerHostAccessScreen.name,
                pathParameters: {'hostId': host.uid},
                queryParameters: {'organizerId': organizer.id},
              ),
            );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-team-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerTeamTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        dock: organizer != null && invites
            ? CatchDock(
                primary: CatchDockAction(
                  key: const ValueKey<String>('team-invite'),
                  label: l10n.hostOrganizerInviteTitle,
                  onPressed: () => invite(organizer.id),
                ),
              )
            : null,
        body: body,
      ),
    );
  }
}
