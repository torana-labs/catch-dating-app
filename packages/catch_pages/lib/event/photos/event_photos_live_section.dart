import 'dart:async';

import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/photos/event_photo_viewer_screen.dart';
import 'package:catch_pages/event/photos/event_photos_controller.dart';
import 'package:catch_pages/event/photos/event_photos_section.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// An event's photos, bound to [eventPhotosControllerProvider]: Add photos
/// runs the picker and the uploads, and a tap opens the photo.
///
/// Someone who may not see the photos gets nothing. Neither does a guest at
/// an event with no photos, unless they can add the first one.
class EventPhotosLiveSection extends ConsumerWidget {
  const EventPhotosLiveSection({
    super.key,
    required this.eventId,
    this.showLoading = true,
    this.extra,
  });

  final String eventId;

  /// False where the event may have no photos, so nothing shows until it is
  /// known.
  final bool showLoading;

  /// Rows after the photos, for this album.
  final List<Widget> Function(EventHostPhotoAlbum album)? extra;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = eventPhotosControllerProvider(eventId);
    final photos = catchAsyncStateFromAsyncValue(ref.watch(provider));
    final state = photos.value;
    if (photos.error case final error? when photos.isTerminalError) {
      return CatchSection(
        title: context.l10n.eventPhotosTitle,
        children: [
          CatchLocalizedErrorState(
            error,
            context: AppErrorContext.event,
            mode: CatchErrorStateMode.inline,
            onRetry: () => ref.retryFailedReads(error, composition: provider),
          ),
        ],
      );
    }
    if (state == null) {
      if (!showLoading) return const SizedBox.shrink();
    } else {
      final album = state.album;
      if (album.access == EventHostPhotoAccess.none ||
          (!album.canManage &&
              !state.canAdd &&
              album.photos.isEmpty &&
              state.uploads.isEmpty)) {
        return const SizedBox.shrink();
      }
    }
    final controller = ref.read(provider.notifier);
    return EventPhotosSection(
      state: state,
      online: !ref.watch(isObviouslyOfflineProvider),
      extra: state == null ? const [] : extra?.call(state.album) ?? const [],
      onAdd: () => unawaited(
        EventPhotosController.addPhotosMutation
            .run(ref, (tx) => tx.get(provider.notifier).addPhotos())
            .catchError((Object error) {
              if (context.mounted) {
                showCatchNoticeError(
                  context,
                  error,
                  errorContext: AppErrorContext.event,
                );
              }
            }),
      ),
      onOpen: (photo) {
        // An hour into the event the links have run out; the open photo
        // picks up the new ones.
        unawaited(controller.refreshExpired().catchError((Object _) {}));
        unawaited(
          EventPhotoViewerScreen.open(
            context,
            eventId: eventId,
            photoId: photo.photoId,
          ),
        );
      },
      onRetry: (photoId) => unawaited(controller.retry(photoId)),
      onDismiss: controller.dismiss,
    );
  }
}
