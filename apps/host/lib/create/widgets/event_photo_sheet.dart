import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_host_app/create/pending_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Asks what to do with the photo at [index] of an event's [count] photos;
/// null when the host closes the sheet.
Future<EventPhotoAction?> showEventPhotoSheet(
  BuildContext context, {
  required int index,
  required int count,
}) => showCatchBottomSheet<EventPhotoAction>(
  context: context,
  builder: (_) => EventPhotoSheet(index: index, count: count),
);

/// What a host can do with one event photo, showing only what is possible
/// from where it stands.
class EventPhotoSheet extends StatelessWidget {
  const EventPhotoSheet({super.key, required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      title: l10n.coreOrderedPhotoPickerActionPhotoOptions,
      child: CatchStack(
        gap: CatchStackGap.none,
        children: [
          for (final action in EventPhotoAction.values)
            if (action.isPossible(index, count))
              CatchMenuRow<EventPhotoAction>.sheet(
                key: ValueKey<String>('event-photo-${action.name}'),
                item: CatchMenuItem<EventPhotoAction>(
                  value: action,
                  label: switch (action) {
                    EventPhotoAction.cover =>
                      PendingCreateCopy.hostCreatePhotoMakeCover,
                    EventPhotoAction.earlier =>
                      l10n.coreOrderedPhotoPickerActionMoveEarlier,
                    EventPhotoAction.later =>
                      l10n.coreOrderedPhotoPickerActionMoveLater,
                    EventPhotoAction.remove =>
                      PendingCreateCopy.hostCreatePhotoRemove,
                  },
                  danger: action == EventPhotoAction.remove,
                ),
                onSelected: (value, _) => Navigator.of(context).pop(value),
              ),
        ],
      ),
    );
  }
}
