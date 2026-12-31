import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_host_app/insights/host_event_report_photos_section.dart';
import 'package:catch_host_app/insights/host_photos_ready_controller.dart';
import 'package:catch_pages/event/photos/event_photos_live_section.dart';
import 'package:catch_pages/event/photos/event_photos_section.dart';
import 'package:catch_pages/event/photos/event_photos_state.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/page_preview.dart';

const _path = '[Event Detail]/Event photos';
const _eventId = 'sunday-doubles';

EventHostPhoto _photo(int index, {bool held = false, bool mine = false}) =>
    EventHostPhoto(
      photoId: 'photo-$index',
      thumbnailUrl: '',
      displayUrl: '',
      width: 1,
      height: 1,
      uploadedByUid: 'guest-$index',
      createdAt: DateTime(2026, 11, 12),
      fromGuest: true,
      held: held,
      mine: mine,
    );

EventHostPhotoAlbum _album({
  EventHostPhotoAccess access = EventHostPhotoAccess.guest,
  bool open = true,
  int maxPhotos = 20,
  List<EventHostPhoto>? photos,
}) => EventHostPhotoAlbum(
  eventId: _eventId,
  organizerName: 'Paper Lantern Club',
  access: access,
  open: open,
  guestPhotos: true,
  maxPhotos: maxPhotos,
  photos: photos ?? [_photo(0, held: true, mine: true), _photo(1), _photo(2)],
  urlsExpireAt: DateTime(2100),
);

const _uploads = [
  EventPhotoUpload(photoId: 'preparing'),
  EventPhotoUpload(
    photoId: 'uploading',
    stage: EventPhotoUploadStage.uploading,
    progress: 0.4,
  ),
  EventPhotoUpload(photoId: 'sharing', stage: EventPhotoUploadStage.sharing),
  EventPhotoUpload(photoId: 'failed', stage: EventPhotoUploadStage.failed),
  EventPhotoUpload(photoId: 'refused', stage: EventPhotoUploadStage.refused),
];

@widgetbook.UseCase(
  name: 'Photo section states',
  type: EventPhotosSection,
  path: _path,
)
Widget eventPhotosSectionStates(BuildContext context) =>
    WidgetbookPageCatalogFrame(
      title: 'EventPhotosSection',
      contractId: 'section.event.photos',
      children: [
        for (final (label, state, online) in [
          ('loading', null, true),
          ('a guest', EventPhotosState(album: _album()), true),
          ('no photos yet', EventPhotosState(album: _album(photos: [])), true),
          (
            'uploading',
            EventPhotosState(album: _album(), uploads: _uploads),
            true,
          ),
          ('full', EventPhotosState(album: _album(maxPhotos: 1)), true),
          ('offline', EventPhotosState(album: _album()), false),
          (
            'the host',
            EventPhotosState(album: _album(access: EventHostPhotoAccess.host)),
            true,
          ),
        ])
          WidgetbookPageStateCard(
            label: label,
            child: EventPhotosSection(
              state: state,
              online: online,
              onAdd: () {},
              onOpen: (_) {},
              onRetry: (_) {},
              onDismiss: (_) {},
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Photo in the strip',
  type: EventPhotoTile,
  path: _path,
)
Widget eventPhotoTile(BuildContext context) => WidgetbookPageCatalogFrame(
  title: 'EventPhotoTile',
  contractId: 'section.event.photos.tile',
  children: [
    for (final caption in [null, 'Waiting for the host'])
      WidgetbookPageStateCard(
        label: caption ?? 'shown',
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: EventPhotosSection.thumbnailWidth,
            child: EventPhotoTile(
              photo: _photo(1),
              caption: caption,
              semanticLabel: 'Photo 1 of 3',
              onOpen: () {},
            ),
          ),
        ),
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Photo on its way',
  type: EventPhotoUploadRow,
  path: _path,
)
Widget eventPhotoUploadRow(BuildContext context) => WidgetbookPageCatalogFrame(
  title: 'EventPhotoUploadRow',
  contractId: 'section.event.photos.upload',
  children: [
    for (final upload in _uploads)
      WidgetbookPageStateCard(
        label: upload.stage.name,
        child: EventPhotoUploadRow(
          upload: upload,
          onRetry: () {},
          onDismiss: () {},
        ),
      ),
  ],
);

@widgetbook.UseCase(
  name: 'A guest adds and opens photos',
  type: EventPhotosLiveSection,
  path: _path,
)
Widget eventPhotosLiveSection(BuildContext context) => ProviderScope(
  overrides: [
    isObviouslyOfflineProvider.overrideWithValue(false),
    eventHostPhotoAlbumProvider(_eventId).overrideWith((ref) async => _album()),
  ],
  child: const Scaffold(
    body: SingleChildScrollView(
      child: EventPhotosLiveSection(eventId: _eventId),
    ),
  ),
);

@widgetbook.UseCase(
  name: 'The host tells guests they are ready',
  type: HostEventReportPhotosSection,
  path: _path,
)
Widget hostEventReportPhotosSection(BuildContext context) => ProviderScope(
  overrides: [
    isObviouslyOfflineProvider.overrideWithValue(false),
    eventHostPhotoAlbumProvider(
      _eventId,
    ).overrideWith((ref) async => _album(access: EventHostPhotoAccess.host)),
    hostPhotosReadyControllerProvider.overrideWith2((_) => _PreviewReady()),
  ],
  child: const Scaffold(
    body: SingleChildScrollView(
      child: HostEventReportPhotosSection(eventId: _eventId),
    ),
  ),
);

class _PreviewReady extends HostPhotosReadyController {
  @override
  Future<EventPhotosReadyNotice> build(String eventId) async =>
      const EventPhotosReadyNotice(available: true);
}
