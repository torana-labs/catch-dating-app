import 'package:catch_events/domain/page_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_ui/catch_ui.dart';

/// The page while it loads: what the tapped card already said about [opening],
/// and stand-in words of the usual length for the rest, which the page draws
/// as grey shapes.
OrganizerDetailBodyState organizerDetailOpeningState({
  required Organizer? opening,
  required AppRole appRole,
  required DateTime now,
}) {
  PageEvent event(int index) => PageEvent(
    eventId: '$index',
    path: '',
    title: CatchSkeleton.sampleRecordTitle,
    activityKind: ActivityKind.openActivity,
    startTime: now,
    endTime: now,
    timezone: null,
    place: CatchSkeleton.sampleLocationText,
    priceLabel: CatchSkeleton.sampleDateText,
  );
  const fact = OrganizerPageFact(
    label: CatchSkeleton.sampleMetadataText,
    value: CatchSkeleton.sampleSupportingText,
  );
  return OrganizerDetailBodyState.fromPage(
    page: OrganizerPage(
      organizerId: opening?.id ?? '',
      path: '',
      name: opening?.name ?? CatchSkeleton.samplePersonName,
      description: List.filled(
        4,
        CatchSkeleton.sampleDescriptionText,
      ).join(' '),
      city: opening == null
          ? CatchSkeleton.sampleLocationText
          : cityLabel(opening.location),
      area: opening?.area,
      category: opening?.publicCategoryLabel,
      verified: false,
      claim: OrganizerPageClaim.claimed,
      logoUrl: opening?.logoPhotoUrl,
      photos: [
        if (opening?.primaryOrganizerPhotoUrl case final url?)
          OrganizerPagePhoto(url: url),
      ],
      facts: const [fact, fact, fact],
      upcomingEvents: [for (var index = 0; index < 3; index++) event(index)],
    ),
    appRole: appRole,
    isPreview: appRole.isHost,
    isAuthenticated: true,
    now: now,
  );
}
