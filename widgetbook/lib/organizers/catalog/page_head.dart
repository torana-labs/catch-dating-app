import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_about_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_notes_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_rail_section.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/page_preview.dart';
import 'fixtures.dart';

const _handlers = OrganizerFollowHandlers(
  onFollow: widgetbookNoop,
  onUnfollow: widgetbookNoop,
  onSignIn: widgetbookNoop,
  onToggleNotifications: widgetbookIgnoreBool,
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
        label: 'format color, no photo',
        child: OrganizerPageCover.of(
          buildOrganizerPage(widgetbookOrganizerMinimalOrganizer),
          bleed: false,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Hero states',
  type: OrganizerHeroImage,
  path: '[Club Detail]/Sections',
)
Widget organizerPageHeroStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerHeroImage',
    catalogId: 'section.club.hero',
    children: [
      WidgetbookPageStateCard(
        label: 'photo',
        child: OrganizerHeroImage(
          page: buildOrganizerPage(widgetbookOrganizerOrganizer),
          bleed: false,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'no photo, the heading in the format color',
        child: OrganizerHeroImage(
          page: buildOrganizerPage(widgetbookOrganizerMinimalOrganizer),
          bleed: false,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'no photo, while the page loads',
        child: OrganizerColorHeader(
          page: buildOrganizerPage(widgetbookOrganizerMinimalOrganizer),
          color: CatchSurfaceColor.tile,
          bleed: false,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Heading states',
  type: OrganizerPageHeader,
  path: '[Club Detail]/Sections',
)
Widget organizerHeadingStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerPageHeader',
    catalogId: 'section.club.heading',
    children: [
      WidgetbookPageStateCard(
        label: 'verified, a long name',
        child: OrganizerPageHeader(
          page: buildOrganizerPage(
            widgetbookOrganizerOrganizer.copyWith(
              name: 'The Lantern Lane Supper and Board Games Society',
            ),
            verified: true,
            category: 'Supper club',
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'not verified',
        child: OrganizerPageHeader(
          page: buildOrganizerPage(widgetbookOrganizerMinimalOrganizer),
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
        label: 'women-led',
        child: OrganizerIdentitySection(
          page: buildOrganizerPage(
            widgetbookOrganizerOrganizer,
            womenLed: true,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'new listing, no stats',
        child: OrganizerIdentitySection(
          page: buildOrganizerPage(widgetbookOrganizerMinimalOrganizer),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'unclaimed',
        child: OrganizerIdentitySection(
          page: buildOrganizerPage(
            widgetbookOrganizerOrganizer,
            claim: OrganizerPageClaim.unclaimed,
            headline: 'Weekly suppers and a monthly games night.',
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'the ways out that end an unclaimed page',
        child: OrganizerClaimSection(
          page: buildOrganizerPage(
            widgetbookOrganizerOrganizer,
            claim: OrganizerPageClaim.unclaimed,
          ),
          onClaim: widgetbookNoop,
          onReport: widgetbookNoop,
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
          onToggle: widgetbookIgnoreBool,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'off',
        child: OrganizerNotificationsRow(
          enabled: false,
          onToggle: widgetbookIgnoreBool,
        ),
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
  name: 'Nothing on the calendar',
  type: OrganizerQuietSection,
  path: '[Club Detail]/Sections',
)
Widget organizerQuietSectionStates(BuildContext context) {
  return const WidgetbookScrollCatalogFrame(
    title: 'OrganizerQuietSection',
    catalogId: 'section.club.next_up.none',
    children: [
      WidgetbookPageStateCard(
        label: 'visitor',
        child: OrganizerQuietSection(follows: false),
      ),
      WidgetbookPageStateCard(
        label: 'follower',
        child: OrganizerQuietSection(follows: true),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Notes states',
  type: OrganizerNotesSection,
  path: '[Club Detail]/Sections',
)
Widget organizerNotesSectionStates(BuildContext context) {
  final gate = OrganizerNote(
    id: 'gate',
    text: 'We meet at the north gate this week.',
    pinned: true,
    createdAt: DateTime(2026, 11, 2),
  );
  final light = OrganizerNote(
    id: 'light',
    text:
        'Bring a light on Wednesdays. The jetty path is dark after seven, '
        'and we wait for everyone at the steps before we set off.',
    pinned: false,
    createdAt: DateTime(2026, 10, 24),
  );
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerNotesSection',
    catalogId: 'section.club.notes',
    children: [
      WidgetbookPageStateCard(
        label: 'pinned, then a longer one',
        child: OrganizerNotesSection(notes: [gate, light]),
      ),
      WidgetbookPageStateCard(
        label: 'one note',
        child: OrganizerNotesSection(notes: [light]),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Links states',
  type: OrganizerLinksSection,
  path: '[Club Detail]/Sections',
)
Widget organizerLinksSectionStates(BuildContext context) {
  final state = OrganizerDetailBodyState.fromPage(
    page: buildOrganizerPage(
      widgetbookOrganizerOrganizer,
      links: [
        OrganizerPageLink(
          id: 'community',
          label: 'Join the WhatsApp community',
          url: Uri.parse('https://chat.whatsapp.com/example'),
          role: OrganizerPageLinkRole.community,
          pinned: true,
        ),
        OrganizerPageLink(
          id: 'shop',
          label: 'Tote bags and mugs',
          subtitle: 'Collect at any supper',
          url: Uri.parse('https://shop.example/lantern-lane'),
          role: OrganizerPageLinkRole.shop,
        ),
      ],
    ),
    organizer: widgetbookOrganizerOrganizer,
  );
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerLinksSection',
    catalogId: 'section.club.links',
    children: [
      WidgetbookPageStateCard(
        label: 'their links, then every channel',
        child: OrganizerLinksSection(
          links: state.links,
          actions: state.contactActions,
          onLinkSelected: (_) {},
          onActionSelected: (_) async {},
        ),
      ),
      WidgetbookPageStateCard(
        label: 'one channel',
        child: OrganizerLinksSection(
          links: const [],
          actions: state.contactActions.take(1).toList(),
          onActionSelected: (_) async {},
        ),
      ),
    ],
  );
}
