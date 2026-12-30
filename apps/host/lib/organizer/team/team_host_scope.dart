import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Builds the ready screen for the owner and what they set so far.
typedef OrganizerTeamAccessBuilder =
    Widget Function(
      BuildContext context,
      Organizer organizer,
      OrganizerAccess access,
    );

/// Opens a team access screen only for the organizer's owner, once the
/// organizer and what its hosts can do are read. Everyone else is told who
/// to ask.
class OrganizerTeamOwnerScope extends ConsumerWidget {
  const OrganizerTeamOwnerScope({
    super.key,
    required this.organizerId,
    required this.builder,
    this.shape = CatchSkeletonBlock.detail,
    this.errorTitle,
  });

  final String organizerId;
  final OrganizerTeamAccessBuilder builder;

  /// The outline of the page [builder] draws.
  final CatchSkeletonBlock shape;

  /// What that page could not load, when it is not team access.
  final String? errorTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    if (scope == null || organizer == null) {
      return OrganizerTeamScaffold(
        body: HostOrganizerScopeBody(
          gap: read.gap,
          error: read.error,
          shape: shape,
          errorTitle: errorTitle ?? l10n.loadFailedTeamAccess,
          onRetry: () =>
              ref.read(hostOrganizerReadActionsProvider).retryScope(),
        ),
      );
    }
    if (!scope.isOwner) {
      return OrganizerTeamScaffold(
        body: CatchPageBody.screen(
          child: CatchEmptyState.because(
            CatchEmptyReason.locked(
              title: l10n.hostOrganizerTeamOwnerOnly,
              message: l10n.hostOrganizerTeamOwnerOnlyBody(
                owner: organizerOwnerName(organizer),
              ),
            ),
            icon: CatchIcons.locked,
          ),
        ),
      );
    }
    final provider = watchOrganizerAccessProvider(organizer.id);
    final value = catchAsyncStateFromAsyncValue(ref.watch(provider));
    final access = value.value;
    final error = value.error;
    if (access != null) return builder(context, organizer, access);
    return OrganizerTeamScaffold(
      body: error != null && !value.isLoading
          ? CatchLocalizedErrorState(
              error,
              title: errorTitle ?? l10n.loadFailedTeamAccess,
              context: AppErrorContext.organizer,
              onRetry: () => ref.invalidate(provider),
            )
          : CatchPageBody.screen(child: CatchSkeleton.page(shape)),
    );
  }
}

/// Team's own bar over a [body] that is not a ready screen yet.
class OrganizerTeamScaffold extends StatelessWidget {
  const OrganizerTeamScaffold({super.key, required this.body});

  final Widget body;

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: CatchScreen(
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: context.l10n.hostOrganizerTeamTitle,
        back: CatchTopBarBack(label: context.l10n.hostOrganizerBack),
      ),
      body: body,
    ),
  );
}

/// [OrganizerTeamOwnerScope] for a screen about one host, who may have left
/// the team since the link was made.
class OrganizerTeamHostScope extends StatelessWidget {
  const OrganizerTeamHostScope({
    super.key,
    required this.organizerId,
    required this.hostId,
    required this.builder,
    this.shape = CatchSkeletonBlock.detail,
    this.errorTitle,
  });

  final String organizerId;
  final String hostId;
  final Widget Function(
    BuildContext context,
    Organizer organizer,
    OrganizerHostProfile host,
    OrganizerAccess access,
  )
  builder;
  final CatchSkeletonBlock shape;
  final String? errorTitle;

  @override
  Widget build(BuildContext context) => OrganizerTeamOwnerScope(
    organizerId: organizerId,
    shape: shape,
    errorTitle: errorTitle,
    builder: (context, organizer, access) {
      final host = organizer.displayHostProfiles
          .where((host) => host.uid == hostId)
          .firstOrNull;
      if (host != null &&
          organizer.isHostedBy(hostId) &&
          !organizer.isOwnedBy(hostId)) {
        return builder(context, organizer, host, access);
      }
      return OrganizerTeamScaffold(
        body: CatchPageBody.screen(
          child: CatchEmptyState.because(
            CatchEmptyReason.gone(
              title: context.l10n.emptyTeamAccessPersonLeftTitle,
              back: CatchEmptyAction(
                label: context.l10n.emptyTeamAccessPersonLeftAction,
                onPressed: () => context.goNamed(
                  Routes.hostOrganizerTeamScreen.name,
                  queryParameters: {'organizerId': organizerId},
                ),
              ),
            ),
            icon: CatchIcons.people,
          ),
        ),
      );
    },
  );
}
