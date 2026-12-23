import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_about_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_events_section.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'fixtures.dart';

@widgetbook.UseCase(
  name: 'More dates states',
  type: OrganizerEventsSection,
  path: '[Club Detail]/Sections',
)
Widget organizerEventsSectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerEventsSection',
    catalogId: 'section.club.schedule',
    children: [
      WidgetbookPageStateCard(
        label: 'upcoming dates',
        child: OrganizerEventsSection(
          events: [
            for (final event in widgetbookOrganizerEvents) pageEventOf(event),
          ],
          onEventSelected: (_) {},
        ),
      ),
      WidgetbookPageStateCard(
        label: 'women-led date',
        child: OrganizerEventsSection(
          events: [
            for (final event in widgetbookOrganizerEvents.take(1))
              pageEventOf(event, womenLed: true),
          ],
          onEventSelected: (_) {},
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Photos states',
  type: OrganizerPhotosSection,
  path: '[Club Detail]/Sections',
)
Widget organizerPhotosSectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerPhotosSection',
    catalogId: 'section.club.photos',
    children: [
      WidgetbookPageStateCard(
        label: 'several photos',
        child: OrganizerPhotosSection(
          page: buildOrganizerPage(widgetbookOrganizerOrganizer),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'one photo',
        child: OrganizerPhotosSection(
          page: buildOrganizerPage(
            widgetbookOrganizerOrganizer.copyWith(
              organizerPhotos: [
                widgetbookOrganizerOrganizer.organizerPhotos.first,
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Reviews states',
  type: OrganizerReviewsSection,
  path: '[Club Detail]/Sections',
)
Widget organizerReviewsSectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerReviewsSection',
    catalogId: 'section.club.reviews',
    children: [
      WidgetbookPageStateCard(
        label: 'latest reviews',
        child: OrganizerReviewsSection(
          page: buildOrganizerPage(
            widgetbookOrganizerOrganizer,
            reviews: widgetbookOrganizerReviews,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'About states',
  type: OrganizerAboutSection,
  path: '[Club Detail]/Sections',
)
Widget organizerAboutSectionStates(BuildContext context) {
  final state = OrganizerDetailBodyState.fromPage(
    page: buildOrganizerPage(widgetbookOrganizerOrganizer),
    organizer: widgetbookOrganizerOrganizer,
    uid: widgetbookOrganizerViewerUid,
    isAuthenticated: true,
  );
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerAboutSection',
    catalogId: 'section.club.overview',
    children: [
      WidgetbookPageStateCard(
        label: 'messageable hosts',
        child: OrganizerAboutSection(
          page: state.page,
          hosts: state.hosts,
          messageableHostUids: state.messageableHostUids,
          isMessageHostPending: false,
          onViewHostProfile: (_) {},
          onMessageHost: (_, _) async {},
        ),
      ),
      WidgetbookPageStateCard(
        label: 'public preview',
        child: OrganizerAboutSection(
          page: state.page,
          hosts: state.hosts,
          messageableHostUids: const {},
          isMessageHostPending: false,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'message pending',
        child: OrganizerAboutSection(
          page: state.page,
          hosts: state.hosts,
          messageableHostUids: state.messageableHostUids,
          isMessageHostPending: true,
          onViewHostProfile: (_) {},
          onMessageHost: (_, _) async {},
        ),
      ),
    ],
  );
}
