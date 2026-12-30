import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_pages/memberships/host_membership_plans_section.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_about_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_events_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_notes_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_rail_section.dart';
import 'package:catch_pages/public_page_layout.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

export 'package:catch_pages/organizer/widgets/organizer_about_section.dart'
    show OrganizerHostMessageHandler, OrganizerHostProfileHandler;
export 'package:catch_pages/organizer/widgets/organizer_events_section.dart'
    show OrganizerEventSelectionHandler;
export 'package:catch_pages/organizer/widgets/organizer_identity_section.dart'
    show OrganizerFollowHandlers;
export 'package:catch_pages/organizer/widgets/organizer_rail_section.dart'
    show OrganizerContactActionHandler, OrganizerLinkHandler;

/// The organizer page: the sections of [OrganizerPageLayout.page], in the
/// order the website shares (contracts/catalogs/public_page_layout.json).
///
/// A phone stacks them under a cover that bleeds to the edges. Wider windows
/// run the cover and who they are across the page, then two columns: a wide
/// rail at the start with the next event and their links, and the rest beside
/// it. Below the expanded size class the columns stack in the same order.
class OrganizerDetailBody extends StatelessWidget {
  const OrganizerDetailBody({
    super.key,
    required this.state,
    this.now,
    this.followHandlers = const OrganizerFollowHandlers(),
    this.onClaim,
    this.onReport,
    this.onEventSelected,
    this.onViewHostProfile,
    this.onMessageHost,
    this.onLinkSelected,
    this.onContactSelected,
  });

  final OrganizerDetailBodyState state;

  /// A fixed clock for the next event's countdown; null reads the time.
  final DateTime? now;
  final OrganizerFollowHandlers followHandlers;
  final VoidCallback? onClaim;
  final VoidCallback? onReport;
  final OrganizerEventSelectionHandler? onEventSelected;
  final OrganizerHostProfileHandler? onViewHostProfile;
  final OrganizerHostMessageHandler? onMessageHost;
  final OrganizerLinkHandler? onLinkSelected;
  final OrganizerContactActionHandler? onContactSelected;

  @override
  Widget build(BuildContext context) {
    final page = state.page;
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    List<Widget> draw(List<OrganizerPageSection> sections) => [
      for (final section in sections)
        if (state.shows(section))
          OrganizerDetailSection(section: section, body: this),
    ];
    const layout = OrganizerPageLayout.page;
    final hero = draw(layout.hero);
    final rail = draw(layout.rail);
    final main = draw(layout.main);

    if (compact) {
      return CatchStack(
        gap: CatchStackGap.none,
        children: [
          OrganizerHeroImage(page: page, bleed: true),
          CatchPageBody(
            child: CatchStack(
              gap: CatchStackGap.section,
              children: [
                CatchStack(gap: CatchStackGap.g20, children: hero),
                ...rail,
                ...main,
              ],
            ),
          ),
        ],
      );
    }

    // The margins grow with the window, so the page starts where its bar does.
    return CatchPageBody.screen(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: GeneratedCatchWebsiteTokens.profileContentMax,
          ),
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              OrganizerHeroImage(page: page, bleed: false),
              // Follow sits beside who they are, at the rail's width; below
              // expanded it stacks under it.
              if (hero case [final only])
                only
              else
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g40,
                  align: CatchStackAlign.end,
                  collapseBelow: CatchWindowSize.expanded,
                  railWidth: CatchStackSize.wide,
                  children: hero,
                ),
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g48,
                collapseBelow: CatchWindowSize.expanded,
                railSide: CatchStackPlacement.start,
                railWidth: CatchStackSize.wide,
                children: [
                  CatchStack(gap: CatchStackGap.g16, children: rail),
                  CatchStack(gap: CatchStackGap.section, children: main),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One section of [body]'s page. The switch names them all, so a section
/// added to the shared layout has to be drawn here too.
class OrganizerDetailSection extends StatelessWidget {
  const OrganizerDetailSection({
    super.key,
    required this.section,
    required this.body,
  });

  final OrganizerPageSection section;
  final OrganizerDetailBody body;

  @override
  Widget build(BuildContext context) {
    final state = body.state;
    final page = state.page;
    final selectEvent = body.onEventSelected;
    return switch (section) {
      OrganizerPageSection.heading => OrganizerIdentitySection(
        page: page,
        onClaim: body.onClaim,
        onReport: body.onReport,
      ),
      OrganizerPageSection.follow => OrganizerFollowSection(
        state: state.followState!,
        handlers: body.followHandlers,
        showsNote: state.nextEvent != null,
      ),
      OrganizerPageSection.nextUp => switch (state.nextEvent) {
        null => OrganizerQuietSection(
          follows: state.followState?.isMember ?? false,
        ),
        final next => OrganizerNextUpSection(
          key: ValueKey<String>('club-schedule-event-${next.eventId}'),
          event: next,
          now: body.now ?? DateTime.now(),
          onOpen: selectEvent == null ? null : () => selectEvent(next),
        ),
      },
      OrganizerPageSection.links => OrganizerLinksSection(
        links: state.links,
        actions: state.contactActions,
        onLinkSelected: body.onLinkSelected,
        onActionSelected: body.onContactSelected,
      ),
      OrganizerPageSection.notes => OrganizerNotesSection(notes: page.notes),
      OrganizerPageSection.moreDates => OrganizerEventsSection(
        organizerWomenLed: page.womenLed,
        events: state.laterEvents,
        onEventSelected: selectEvent,
      ),
      OrganizerPageSection.memberships => HostMembershipPlansSection(
        organizerId: page.organizerId,
        // The organizer's market currency, as the Host app prices plans.
        currency: currencyCodeForCityName(page.city),
      ),
      OrganizerPageSection.photos => OrganizerPhotosSection(page: page),
      OrganizerPageSection.reviews => OrganizerReviewsSection(page: page),
      OrganizerPageSection.about => OrganizerAboutSection(
        page: page,
        hosts: state.hosts,
        messageableHostUids: state.messageableHostUids,
        isMessageHostPending: state.isMessageHostPending,
        onViewHostProfile: state.isAuthenticated
            ? body.onViewHostProfile
            : null,
        onMessageHost: body.onMessageHost,
      ),
    };
  }
}
