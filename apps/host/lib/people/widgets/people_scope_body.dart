import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the People tab shows before an organizer is selected: loading, a
/// sign-in prompt, no organizer to run yet, or a failed read.
class HostPeopleScopeBody extends StatelessWidget {
  const HostPeopleScopeBody({
    super.key,
    required this.organizer,
    required this.onRetry,
    required this.onSignIn,
    required this.onCreateOrganizer,
    this.shape = CatchSkeletonBlock.rows,
  });

  final HostPeopleOrganizer organizer;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;
  final VoidCallback onCreateOrganizer;

  /// The outline of the page this stands in for.
  final CatchSkeletonBlock shape;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody.screen(
      child: switch (organizer.scope) {
        HostPeopleScope.loading ||
        HostPeopleScope.ready => CatchSkeleton.page(shape),
        HostPeopleScope.signedOut => CatchEmptyState.because(
          CatchEmptyReason.locked(
            title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
            message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
            action: CatchEmptyAction(
              label: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
              onPressed: onSignIn,
            ),
          ),
          icon: CatchIcons.locked,
        ),
        HostPeopleScope.noOrganizer => CatchEmptyState.because(
          CatchEmptyReason.firstUse(
            title: l10n.hostEventsNoOrganizerTitle,
            message: l10n.emptyTodayNoOrganizerYetBody,
            action: CatchEmptyAction(
              label: l10n.hostEventsCreateOrganizer,
              onPressed: onCreateOrganizer,
            ),
          ),
          icon: CatchIcons.organizer,
        ),
        HostPeopleScope.error => CatchLocalizedErrorState(
          organizer.error ?? StateError('The organizers could not be read'),
          title: l10n.loadFailedYourOrganizers,
          context: AppErrorContext.organizer,
          onRetry: onRetry,
        ),
      },
    );
  }
}
