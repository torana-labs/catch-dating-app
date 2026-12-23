import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_about_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_events_section.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'fixtures.dart';

@widgetbook.UseCase(
  name: 'Coming up states',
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
          organizerName: widgetbookOrganizerOrganizer.name,
          events: [
            for (final event in widgetbookOrganizerEvents) pageEventOf(event),
          ],
          onEventSelected: (_) {},
        ),
      ),
      WidgetbookPageStateCard(
        label: 'nothing published',
        child: OrganizerEventsSection(
          organizerName: widgetbookOrganizerOrganizer.name,
          events: const [],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Moments states',
  type: OrganizerMomentsSection,
  path: '[Club Detail]/Sections',
)
Widget organizerMomentsSectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerMomentsSection',
    catalogId: 'section.club.photos',
    children: [
      WidgetbookPageStateCard(
        label: 'several photos',
        child: OrganizerMomentsSection(
          page: buildOrganizerPage(widgetbookOrganizerOrganizer),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'one photo',
        child: OrganizerMomentsSection(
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
  name: 'Rating states',
  type: OrganizerRatingSection,
  path: '[Club Detail]/Sections',
)
Widget organizerRatingSectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerRatingSection',
    catalogId: 'section.club.rating',
    children: [
      WidgetbookPageStateCard(
        label: 'rated with reviews',
        child: OrganizerRatingSection(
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
  name: 'Stars row states',
  type: OrganizerStarsRow,
  path: '[Club Detail]/Sections',
)
Widget organizerStarsRowStates(BuildContext context) {
  return const WidgetbookScrollCatalogFrame(
    title: 'OrganizerStarsRow',
    catalogId: 'section.club.rating.stars',
    children: [
      WidgetbookPageStateCard(
        label: 'most',
        child: OrganizerStarsRow(stars: 5, count: 18, total: 24),
      ),
      WidgetbookPageStateCard(
        label: 'none',
        child: OrganizerStarsRow(stars: 1, count: 0, total: 24),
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
