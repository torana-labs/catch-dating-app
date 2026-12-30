import 'package:catch_host_app/organizer/host_organizer_journey_section.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_journey_repository.dart';
import 'package:catch_organizers/domain/organizer_journey.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Your page so far: where the page came from, what has happened to it and
/// what comes next. The Organizer tab opens it while guests can't see the
/// page yet; it is read only then.
class OrganizerJourneyScreen extends ConsumerWidget {
  const OrganizerJourneyScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: initialOrganizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        errorTitle: context.l10n.loadFailedTheHistory,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.has(OrganizerPermission.page)) {
      body = OrganizerLockedBody(
        member: member,
        permission: OrganizerPermission.page,
      );
    } else {
      final journeys = organizerJourneysProvider(organizer.id);
      body = CatchAsyncBoundary<List<OrganizerJourney>>(
        value: ref.watch(journeys),
        onRetry: () => ref.invalidate(journeys),
        errorContext: AppErrorContext.organizer,
        errorTitle: l10n.loadFailedTheHistory,
        initialLoadTimeout: null,
        loadingBuilder: (context) => const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        ),
        builder: (context, journeys) => CatchPageBody.screen(
          child: journeys.isEmpty
              ? CatchEmptyState.because(
                  CatchEmptyReason.fillsItself(
                    title: l10n.hostOrganizerJourneyEmpty,
                  ),
                  icon: CatchIcons.history,
                )
              : HostOrganizerJourneySection(
                  journey: journeys.first,
                  titled: false,
                ),
        ),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-journey-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostJourneyTitle,
          back: CatchTopBarBack(
            label: l10n.hostOrganizerBack,
            onPressed: () => context.goNamed(
              Routes.hostOrganizerScreen.name,
              queryParameters: {
                'organizerId': ?(initialOrganizerId ?? organizer?.id),
              },
            ),
          ),
        ),
        body: body,
      ),
    );
  }
}
