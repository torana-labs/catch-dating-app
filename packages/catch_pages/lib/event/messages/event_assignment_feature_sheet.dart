import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/messages/event_assignment_feature_choices_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The backend discovers only this verified respondent's answers. A separate
/// matching decision is required for each answer; prior grants stay visible.
class EventAssignmentFeatureSheet extends ConsumerWidget {
  const EventAssignmentFeatureSheet({super.key, required this.eventId});
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authenticatedSessionProvider);
    return CatchSheet.standard(
      title: context.l10n.eventMatchingTitle,
      child: switch (session) {
        AsyncData(:final value) => EventAssignmentFeatureChoicesSection(
          key: ValueKey((eventId, value)),
          eventId: eventId,
          session: value,
        ),
        AsyncError() => CatchSection.failed(
          message: context.l10n.loadFailedYourChoices,
          retryLabel: context.l10n.sharedActionTryAgain,
          onRetry: () => ref.invalidate(authenticatedSessionProvider),
        ),
        AsyncLoading() => const CatchSection.loading(),
      },
    );
  }
}
