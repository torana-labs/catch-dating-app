import 'dart:async';

import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/photos/event_photos_controller.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An event's photos full screen: swipe between them, pinch to zoom, close
/// to go back. Whoever added a photo, or the host, can remove it; the host
/// shows a held one; anyone else can report it.
///
/// Guests cannot save or download photos from here; there is deliberately no
/// download action (a conservative default pending the owner's decision).
class EventPhotoViewerScreen extends ConsumerStatefulWidget {
  const EventPhotoViewerScreen({
    super.key,
    required this.eventId,
    required this.initialPhotoId,
  });

  final String eventId;
  final String initialPhotoId;

  /// Opens the viewer over the current route.
  static Future<void> open(
    BuildContext context, {
    required String eventId,
    required String photoId,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          EventPhotoViewerScreen(eventId: eventId, initialPhotoId: photoId),
    ),
  );

  @override
  ConsumerState<EventPhotoViewerScreen> createState() =>
      _EventPhotoViewerScreenState();
}

enum _PhotoChange { show, remove, report }

class _EventPhotoViewerScreenState
    extends ConsumerState<EventPhotoViewerScreen> {
  PageController? _pages;
  int _index = 0;

  /// The change made last; while it is on its way only its button spins.
  _PhotoChange? _change;

  bool get _busy => ref.read(EventPhotosController.reviewMutation).isPending;

  EventPhotosControllerProvider get _provider =>
      eventPhotosControllerProvider(widget.eventId);

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = catchAsyncStateFromAsyncValue(ref.watch(_provider)).value;
    final photos = state?.photos ?? const <EventHostPhoto>[];
    final host = state?.album.canManage ?? false;
    final review = ref.watch(EventPhotosController.reviewMutation);
    final running = review.isPending ? _change : null;
    final failure = review.hasError
        ? CatchLocalizedErrorBanner.mutation(
            mutation: review,
            context: AppErrorContext.event,
          )
        : null;
    // The last photo was removed, so there is nothing left to look at.
    ref.listen(_provider, (_, next) {
      if (next.value?.photos.isEmpty ?? false) {
        unawaited(Navigator.of(context).maybePop());
      }
    });
    if (photos.isNotEmpty && _pages == null) {
      final start = photos.indexWhere(
        (photo) => photo.photoId == widget.initialPhotoId,
      );
      _index = start < 0 ? 0 : start;
      _pages = PageController(initialPage: _index);
    }
    if (_index >= photos.length && photos.isNotEmpty) {
      _index = photos.length - 1;
    }
    final photo = photos.isEmpty ? null : photos[_index];
    final canRemove = photo != null && (host || photo.mine);
    final remove = CatchDockAction(
      key: const ValueKey<String>('event-photo-remove'),
      label: l10n.eventPhotosRemove,
      loading: running == _PhotoChange.remove,
      onPressed: photo == null ? null : () => _remove(photo),
    );
    // Media sit on night, as platform photo viewers do; the close button
    // and the count read on it.
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: CatchScreen.fixed(
        key: const ValueKey<String>('event-photo-viewer'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: photos.length > 1
              ? l10n.eventPhotosViewerCount(
                  index: _index + 1,
                  count: photos.length,
                )
              : null,
          back: CatchTopBarBack(
            label: l10n.eventPhotosViewerClose,
            close: true,
          ),
          action: photo == null || photo.mine || (host && !photo.fromGuest)
              ? null
              : CatchTopBarAction(
                  label: l10n.eventPhotosReport,
                  status: running == _PhotoChange.report
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () => _report(photo),
                ),
          // Looking is the point here, so removing stays small in the bar. A
          // held photo says what happens to it in the dock instead.
          actions: [
            if (canRemove && !photo.held)
              CatchIconAction.toolbar(
                key: const ValueKey<String>('event-photo-remove'),
                icon: CatchIcons.delete,
                tooltip: l10n.eventPhotosRemove,
                onPressed: running == _PhotoChange.remove
                    ? null
                    : () => _remove(photo),
              ),
          ],
        ),
        body: photos.isEmpty
            ? Center(
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: CatchSkeleton.box(height: double.infinity),
                ),
              )
            : PageView.builder(
                controller: _pages,
                itemCount: photos.length,
                onPageChanged: (index) {
                  setState(() => _index = index);
                  // What failed was about the photo before this one.
                  if (ref.read(EventPhotosController.reviewMutation).hasError) {
                    EventPhotosController.reviewMutation.reset(ref);
                  }
                },
                itemBuilder: (context, index) => InteractiveViewer(
                  key: ValueKey<String>('event-photo-viewer-$index'),
                  maxScale: 4,
                  child: Center(
                    child: CatchNetworkImage(
                      photos[index].displayUrl,
                      fit: BoxFit.contain,
                      aspect: photos[index].aspectRatio,
                      semanticLabel: l10n.eventPhotosViewerPhotoLabel(
                        index: index + 1,
                        count: photos.length,
                      ),
                    ),
                  ),
                ),
              ),
        // Report and Remove are icons in the bar, with nothing over them, so
        // what failed stands at the bottom, where the held photo's buttons are.
        dock: !canRemove || !photo.held
            ? failure == null
                  ? null
                  : CatchDock.custom(child: failure)
            : CatchDock(
                header: CatchStack(
                  children: [
                    CatchText(switch (photo.heldReason) {
                      _ when !host => l10n.eventPhotosHeldMine,
                      EventPhotoHeldReason.reported =>
                        l10n.eventPhotosHeldReported,
                      EventPhotoHeldReason.unscreened =>
                        l10n.eventPhotosHeldUnscreened,
                      EventPhotoHeldReason.flagged ||
                      null => l10n.eventPhotosHeldFlagged,
                    }),
                    ?failure,
                  ],
                ),
                primary: host
                    ? CatchDockAction(
                        key: const ValueKey<String>('event-photo-show'),
                        label: l10n.eventPhotosShow,
                        loading: running == _PhotoChange.show,
                        onPressed: () => _show(photo),
                      )
                    : remove,
                secondary: host ? remove : null,
              ),
      ),
    );
  }

  Future<void> _show(EventHostPhoto photo) async {
    if (_busy) return;
    setState(() => _change = _PhotoChange.show);
    await _run(
      (photos) => photos.show(photo.photoId),
      done: (_) => context.l10n.eventPhotosShown,
    );
  }

  Future<void> _remove(EventHostPhoto photo) async {
    if (_busy) return;
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.eventPhotosRemoveTitle,
      message: l10n.eventPhotosRemoveBody,
      confirmLabel: l10n.eventPhotosRemove,
      cancelLabel: l10n.eventPhotosRemoveKeep,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _change = _PhotoChange.remove);
    await _run((photos) => photos.remove(photo.photoId));
  }

  Future<void> _report(EventHostPhoto photo) async {
    if (_busy) return;
    final l10n = context.l10n;
    final reason = await showCatchSelectionSheet<String?>(
      context: context,
      title: l10n.eventPhotosReportTitle,
      subtitle: l10n.eventPhotosReportBody,
      value: null,
      items: [
        for (final (value, label) in [
          ('privacy', l10n.eventPhotosReportMe),
          ('inappropriate', l10n.eventPhotosReportInappropriate),
          ('harassment', l10n.eventPhotosReportHarassment),
          ('other', l10n.eventPhotosReportOther),
        ])
          CatchSelectionMenuItem(value: value, label: label),
      ],
    );
    if (reason == null || !mounted) return;
    setState(() => _change = _PhotoChange.report);
    await _run(
      (photos) => photos.report(photo.photoId, reason),
      done: (hidden) => hidden
          ? context.l10n.eventPhotosReportedHidden
          : context.l10n.eventPhotosReported,
    );
  }

  Future<void> _run<T>(
    Future<T> Function(EventPhotosController photos) change, {
    String Function(T result)? done,
  }) async {
    try {
      late final T result;
      await EventPhotosController.reviewMutation.run(ref, (tx) async {
        result = await change(tx.get(_provider.notifier));
      });
      if (mounted && done != null) showCatchNotice(context, done(result));
    } on Object {
      // The notice at the bottom says why.
    }
  }
}
