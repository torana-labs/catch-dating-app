import 'package:catch_host_app/live/assistance/event_assistance_break_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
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
      if (next case EventParticipationForm(phase: EventAssistancePhase.saved)) {
        Navigator.of(context).pop();
      }
    });
    final form = switch (state) {
      final EventParticipationForm form => form,
      _ => null,
    };
    return EventAssistanceReviewSheet<EventParticipationSession>(
      title: guestName,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        EventParticipationUnavailable(:final error) => error,
        EventParticipationIdle() || EventParticipationForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      // The editor keeps why a save failed, so the sheet has no more to add.
      builder: (_, review, _, _) => EventAssistanceBreakForm(
        guestName: guestName,
        review: review,
        form: form,
        editor: ref.read(owner.notifier),
        onReload: () => ref.read(query.notifier).reload(),
      ),
    );
  }
}
