import 'package:catch_host_app/people/parts/people_person_row.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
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
  });

  final HostPeopleOrganizer organizer;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostPeopleState>(
      data: switch (organizer.scope) {
        HostPeopleScope.loading ||
        HostPeopleScope.ready => const CatchData.loading(),
        HostPeopleScope.signedOut => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.locked,
            title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
            message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
            actions: [
              CatchButton(
                label: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
                onPressed: onSignIn,
              ),
            ],
          ),
        ),
        HostPeopleScope.noOrganizer => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.organizer,
            title: l10n.hostPeopleNoOrganizerTitle,
            message: l10n.hostPeopleNoOrganizerBody,
          ),
        ),
        HostPeopleScope.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostPeopleErrorTitle,
            message: l10n.hostPeopleErrorBody,
            retryLabel: l10n.hostPeopleRetry,
            onRetry: onRetry,
          ),
        ),
      },
      sample: hostPeopleSample,
      sectionsBuilder: (state) => [
        CatchSection(
          children: [
            for (final contact in state.people)
              PeoplePersonRow(contact: contact, onTap: null),
          ],
        ),
      ],
    );
  }
}
