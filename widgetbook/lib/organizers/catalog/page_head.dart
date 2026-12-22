import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_rail_section.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/page_preview.dart';
import 'fixtures.dart';

const _handlers = OrganizerFollowHandlers(
  onFollow: widgetbookNoop,
  onUnfollow: widgetbookNoop,
  onSignIn: widgetbookNoop,
  onToggleNotifications: widgetbookNoop,
  onShare: widgetbookNoop,
);

OrganizerDetailFollowState _followState({
  bool isMember = false,
  bool isAuthenticated = true,
  bool isMutating = false,
  bool pushNotificationsEnabled = false,
}) {
  return OrganizerDetailFollowState(
    isMember: isMember,
    isAuthenticated: isAuthenticated,
    isMutating: isMutating,
    pushNotificationsEnabled: pushNotificationsEnabled,
    isPushMutating: false,
  );
}

@widgetbook.UseCase(
  name: 'Cover states',
  type: OrganizerPageCover,
  path: '[Club Detail]/Sections',
)
Widget organizerPageCoverStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerPageCover',
    catalogId: 'section.club.cover',
    children: [
      WidgetbookPageStateCard(
        label: 'photo cover',
        child: OrganizerPageCover.of(
          buildOrganizerPage(widgetbookOrganizerOrganizer),
          bleed: false,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'format colour, no photo',
        child: OrganizerPageCover.of(
          buildOrganizerPage(widgetbookOrganizerMinimalOrganizer),
          bleed: false,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Identity states',
  type: OrganizerIdentitySection,
  path: '[Club Detail]/Sections',
)
Widget organizerIdentitySectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerIdentitySection',
    catalogId: 'section.club.identity',
    children: [
      WidgetbookPageStateCard(
        label: 'verified, followers and rating',
        child: OrganizerIdentitySection(
          page: buildOrganizerPage(
            widgetbookOrganizerOrganizer,
            verified: true,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'new listing, no stats',
        child: OrganizerIdentitySection(
          page: buildOrganizerPage(widgetbookOrganizerMinimalOrganizer),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Follow states',
  type: OrganizerFollowSection,
  path: '[Club Detail]/Sections',
)
Widget organizerFollowSectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerFollowSection',
    catalogId: 'section.club.follow',
    children: [
      WidgetbookPageStateCard(
        label: 'signed out',
        child: OrganizerFollowSection(
          state: _followState(isAuthenticated: false),
          handlers: _handlers,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'visitor',
        child: OrganizerFollowSection(
          state: _followState(),
          handlers: _handlers,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'following, notifications on',
        child: OrganizerFollowSection(
          state: _followState(isMember: true, pushNotificationsEnabled: true),
          handlers: _handlers,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'follow pending',
        child: OrganizerFollowSection(
          state: _followState(isMutating: true),
          handlers: _handlers,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Notifications row states',
  type: OrganizerNotificationsRow,
  path: '[Club Detail]/Sections',
)
Widget organizerNotificationsRowStates(BuildContext context) {
  return const WidgetbookScrollCatalogFrame(
    title: 'OrganizerNotificationsRow',
    catalogId: 'section.club.follow.notifications',
    children: [
      WidgetbookPageStateCard(
        label: 'on',
        child: OrganizerNotificationsRow(
          enabled: true,
          onToggle: widgetbookNoop,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'off, pending',
        child: OrganizerNotificationsRow(enabled: false, onToggle: null),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Next up states',
  type: OrganizerNextUpSection,
  path: '[Club Detail]/Sections',
)
Widget organizerNextUpSectionStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerNextUpSection',
    catalogId: 'section.club.next_up',
    children: [
      for (final event in widgetbookOrganizerEvents.take(2))
        WidgetbookPageStateCard(
          label: pageEventOf(event).title,
          child: OrganizerNextUpSection(
            event: pageEventOf(event),
            now: widgetbookOrganizerNow,
            onOpen: widgetbookNoop,
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Socials states',
  type: OrganizerSocialsSection,
  path: '[Club Detail]/Sections',
)
Widget organizerSocialsSectionStates(BuildContext context) {
  final state = OrganizerDetailBodyState.fromPage(
    page: buildOrganizerPage(widgetbookOrganizerOrganizer),
    organizer: widgetbookOrganizerOrganizer,
  );
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerSocialsSection',
    catalogId: 'section.club.socials',
    children: [
      WidgetbookPageStateCard(
        label: 'every channel',
        child: OrganizerSocialsSection(
          actions: state.contactActions,
          onSelected: (_) async {},
        ),
      ),
      WidgetbookPageStateCard(
        label: 'one channel',
        child: OrganizerSocialsSection(
          actions: state.contactActions.take(1).toList(),
          onSelected: (_) async {},
        ),
      ),
    ],
  );
}
