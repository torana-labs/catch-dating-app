import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_host_app/insights/host_event_report_photos_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Photos extends Fake implements EventHostPhotosRepository {
  Object? failure = StateError('offline');

  @override
  Future<EventHostPhotoAlbum> listPhotos(String eventId) async {
    if (failure case final failure?) throw failure;
    return EventHostPhotoAlbum(
      eventId: eventId,
      organizerName: 'Lantern Lane Social',
      access: EventHostPhotoAccess.host,
      maxPhotos: 20,
      photos: const [],
      urlsExpireAt: DateTime(2100),
      guestPhotos: true,
    );
  }

  @override
  Future<EventPhotosReadyNotice> photosReady(
    String eventId, {
    required bool send,
  }) async => const EventPhotosReadyNotice(available: false);
}

void main() {
  testWidgets('photos that cannot be read stay on the report with a retry', (
    tester,
  ) async {
    final photos = _Photos();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        observers: [FailedReadRecorder()],
        overrides: [
          eventHostPhotosRepositoryProvider.overrideWithValue(photos),
          isObviouslyOfflineProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CatchRoot(
            child: CatchScreen(
              body: CatchPageBody(
                child: HostEventReportPhotosSection(eventId: 'trivia'),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.text('We couldn’t load photos'), findsOneWidget);
    expect(find.text('No photos yet'), findsNothing);

    photos.failure = null;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('We couldn’t load photos'), findsNothing);
    expect(find.text('No photos yet'), findsOneWidget);
  });
}
