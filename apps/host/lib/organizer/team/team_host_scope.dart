import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  });

  final String organizerId;
  final OrganizerTeamAccessBuilder builder;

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
          onRetry: () =>
              ref.read(hostOrganizerReadActionsProvider).retryScope(),
        ),
      );
    }
    if (!scope.isOwner) {
      return OrganizerTeamScaffold(
        body: OrganizerTeamWaitBody(
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.locked,
              title: l10n.hostOrganizerTeamOwnerOnly,
              message: l10n.hostOrganizerTeamOwnerOnlyBody(
                owner: organizerOwnerName(organizer),
              ),
            ),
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
      body: OrganizerTeamWaitBody(
        error != null && !value.isLoading
            ? catchDataFailed(
                context,
                error,
                failed: l10n.hostOrganizerAccessReadFailed,
                errorContext: AppErrorContext.organizer,
                onRetry: () => ref.invalidate(provider),
              )
            : const CatchData.loading(),
      ),
    );
  }
}

/// What stands where the switches go before there are any: their shapes while
/// they are read, or why there are none.
class OrganizerTeamWaitBody extends StatelessWidget {
  const OrganizerTeamWaitBody(this.data, {super.key});

  final CatchData<int> data;

  @override
  Widget build(BuildContext context) => CatchDataBody<int>(
    data: data,
    sample: 4,
    sectionsBuilder: (rows) => [
      CatchSection(
        title: CatchSkeleton.samplePersonName,
        children: [
          for (var row = 0; row < rows; row += 1)
            const CatchSettingRow(
              title: CatchSkeleton.sampleRecordTitle,
              support: CatchSkeleton.sampleDescriptionText,
              contractExemption: 'A grey shape while the page is read.',
              value: false,
              onChanged: null,
            ),
        ],
      ),
    ],
  );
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

  @override
  Widget build(BuildContext context) => OrganizerTeamOwnerScope(
    organizerId: organizerId,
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
        body: OrganizerTeamWaitBody(
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.people,
              title: context.l10n.hostOrganizerTeamGone,
            ),
          ),
        ),
      );
    },
  );
}
