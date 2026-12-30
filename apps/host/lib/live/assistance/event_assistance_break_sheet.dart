import 'package:catch_host_app/live/assistance/event_assistance_break_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_provider.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Marks one guest as here, on a break or gone home. A change that did not
/// get an answer keeps waiting for a retry, even after the sheet closes.
class EventAssistanceBreakSheet extends ConsumerWidget {
  const EventAssistanceBreakSheet({
    super.key,
    required this.scope,
    required this.guestName,
  });

  final EventAssistanceGuestScope scope;
  final String guestName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventAssistanceParticipationReviewProvider(scope);
    final page = ref.watch(query);
    final owner = eventAssistanceParticipationEditorProvider(scope);
    final state = ref.watch(owner);
    ref.listen(owner, (_, next) {
      if (next case EventParticipationForm(
        phase: EventParticipationEditorPhase.saved,
      )) {
        Navigator.of(context).pop();
      }
    });
    final form = switch (state) {
      final EventParticipationForm form => form,
      _ => null,
    };
    return PopScope(
      canPop: state.canDismiss,
      child: CatchSheet.standard(
        key: const ValueKey<String>('event-break-sheet'),
        title: guestName,
        child: switch (state) {
          EventParticipationUnavailable(:final error) =>
            CatchLocalizedErrorState(
              error,
              title: context.l10n.loadFailedThisGuest,
              onRetry: () => ref.retryFailedReads(error, composition: owner),
            ),
          EventParticipationIdle() || EventParticipationForm() =>
            CatchAsyncBoundary<EventParticipationSession>(
              value: form == null ? page : AsyncData(form.review),
              initialLoadTimeout: null,
              onRetry: () => ref.read(query.notifier).reload(),
              loadingBuilder: (_) => const CatchSection.loading(rows: 3),
              errorBuilder: (_, error, _, retry) => CatchLocalizedErrorState(
                error,
                title: context.l10n.loadFailedThisGuest,
                onRetry: retry,
              ),
              builder: (_, review) => EventAssistanceBreakForm(
                review: review,
                form: form,
                editor: ref.read(owner.notifier),
                onReload: () => ref.read(query.notifier).reload(),
              ),
            ),
        },
      ),
    );
  }
}
