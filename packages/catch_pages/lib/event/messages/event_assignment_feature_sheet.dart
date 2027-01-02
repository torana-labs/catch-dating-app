import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/messages/event_assignment_feature_choices_section.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    final session = catchAsyncStateFromAsyncValue(
      ref.watch(authenticatedSessionProvider),
    );
    return CatchSheet.sections([
      if (session.hasError)
        CatchLocalizedErrorBanner(
          session.error!,
          title: context.l10n.eventMatchingFailed,
          onRetry: () => ref.invalidate(authenticatedSessionProvider),
        )
      else
        EventAssignmentFeatureChoicesSection(
          key: ValueKey((eventId, session.value)),
          eventId: eventId,
          session: session.value,
        ),
    ], title: context.l10n.eventMatchingTitle);
  }
}
