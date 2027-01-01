import 'dart:async';

import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_entry_controller.dart';
import 'package:catch_pages/event/event_entry_section.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The guest's pair or team at [event], read and changed through
/// [EventEntryController].
class EventEntrySurface extends ConsumerWidget {
  const EventEntrySurface({
    super.key,
    required this.event,
    required this.booked,
    required this.invitedTo,
  });

  final Event event;
  final bool booked;

  /// The pair or team a link invited the guest to.
  final String? invitedTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = eventEntryControllerProvider(
      event.id,
      booked: booked,
      invitedTo: invitedTo,
    );
    final entry = catchAsyncStateFromAsyncValue(ref.watch(provider));
    final changeMutation = EventEntryController.changeMutation(event.id);
    final shareMutation = EventEntryController.shareMutation(event.id);
    final change = ref.watch(changeMutation);
    final sharing = ref.watch(shareMutation);

    void run(Future<void> Function(EventEntryController entry) action) {
      if (sharing.hasError) shareMutation.reset(ref);
      changeMutation
          .run(ref, (tx) => action(tx.get(provider.notifier)))
          .ignore();
    }

    Future<void> start() async {
      final kind = entry.value?.kind;
      if (kind == null) return;
      final name = await showEventEntryNameSheet(context, kind: kind);
      if (name != null && context.mounted) run((entry) => entry.start(name));
    }

    void share(BuildContext anchor, EventEntryMine mine) {
      final l10n = context.l10n;
      final box = anchor.findRenderObject() as RenderBox?;
      final text = l10n.eventEntryShareText(
        name: mine.name,
        eventTitle: event.title,
      );
      final link = AppDeepLinks.eventTeam(
        eventId: event.id,
        entryId: mine.entryId,
      );
      shareMutation
          .run(
            ref,
            (tx) => tx
                .get(externalShareControllerProvider)
                .shareText(
                  subject: l10n.eventEntryJoinNamed(name: mine.name),
                  text: '$text\n$link',
                  origin: box == null
                      ? null
                      : box.localToGlobal(Offset.zero) & box.size,
                ),
          )
          .ignore();
    }

    return EventEntrySection(
      view: entry.value,
      invited: invitedTo != null,
      failed: entry.hasError,
      pending: change.isPending,
      error: failedMutationError(change),
      shareFailed: sharing.hasError,
      onRetry: () => ref.invalidate(provider),
      onStart: () => unawaited(start()),
      onJoin: (entryId) => run((entry) => entry.join(entryId)),
      onLeave: () => run((entry) => entry.leave()),
      onShare: share,
    );
  }
}
