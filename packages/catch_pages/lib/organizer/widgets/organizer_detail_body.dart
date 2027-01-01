import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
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
    show
        OrganizerHostMessageHandler,
        OrganizerHostProfileHandler,
        OrganizerMessageFailure;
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
    this.followError,
    this.messageFailure,
  }) : loading = false,
       opening = null;

  /// The page while it loads. What the tapped card said stays readable where
  /// the page will show it; every other section waits as grey shapes.
  const OrganizerDetailBody.loading({
    super.key,
    required this.state,
    required this.opening,
  }) : loading = true,
       now = null,
       followHandlers = const OrganizerFollowHandlers(),
       onClaim = null,
       onReport = null,
       onEventSelected = null,
       onViewHostProfile = null,
       onMessageHost = null,
       onLinkSelected = null,
       onContactSelected = null,
       followError = null,
       messageFailure = null;

  final OrganizerDetailBodyState state;

  final bool loading;

  /// The organizer whose card was tapped, while the page loads.
  final Organizer? opening;

  /// Why the last follow or unfollow failed, said under the button.
  final String? followError;

  /// Which host could not be written to, and why.
  final OrganizerMessageFailure? messageFailure;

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
    final opening = this.opening;
    List<Widget> draw(Iterable<OrganizerPageSection> sections) => [
      for (final section in sections)
        if (state.shows(section))
          CatchSkeleton.content(
            enabled:
                loading &&
                !(opening != null && section == OrganizerPageSection.heading),
            child: OrganizerDetailSection(section: section, body: this),
          ),
    ];

    const layout = OrganizerPageLayout.page;
    final hero = draw(layout.hero);
    final rail = draw(layout.rail);
    final closing = [
      // The ways out of a page built from public pages come after the page.
      if (!page.isClaimed)
        OrganizerClaimSection(page: page, onClaim: onClaim, onReport: onReport),
    ];

    if (compact) {
      return CatchStack(
        gap: CatchStackGap.none,
        children: [
          OrganizerTopSection(body: this, bleed: true),
          CatchPageBody(
            child: CatchStack(
              gap: CatchStackGap.section,
              children: [
                CatchStack(gap: CatchStackGap.g20, children: hero),
                ...rail,
                ...draw(layout.main),
                ...closing,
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
              OrganizerTopSection(body: this, bleed: false),
              ...draw(
                layout.hero.where(
                  (section) => section != OrganizerPageSection.follow,
                ),
              ),
              // The first column holds what a guest does here: follow, book
              // the next date, pick a later one. What the organizer is like
              // stands beside it. Below expanded they stack in the order the
              // phone has.
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g48,
                collapseBelow: CatchWindowSize.expanded,
                railSide: CatchStackPlacement.start,
                railWidth: CatchStackSize.wide,
                children: [
                  CatchStack(
                    gap: CatchStackGap.section,
                    children: [
                      CatchStack(
                        gap: CatchStackGap.g16,
                        children: [
                          ...draw(
                            layout.hero.where(
                              (section) =>
                                  section == OrganizerPageSection.follow,
                            ),
                          ),
                          ...rail,
                        ],
                      ),
                      ...draw(
                        layout.main.where(
                          (section) =>
                              section == OrganizerPageSection.moreDates,
                        ),
                      ),
                    ],
                  ),
                  CatchStack(
                    gap: CatchStackGap.section,
                    children: [
                      ...draw(
                        layout.main.where(
                          (section) =>
                              section != OrganizerPageSection.moreDates,
                        ),
                      ),
                      ...closing,
                    ],
                  ),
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
        preview: state.isPreview,
      ),
      OrganizerPageSection.follow => CatchStack(
        children: [
          OrganizerFollowSection(
            state: state.followState!,
            handlers: body.followHandlers,
            failed: body.followError != null,
            showsNote: state.nextEvent != null,
          ),
          if (body.followError case final error?)
            CatchNotice.inline(body: error, tone: CatchNoticeTone.danger),
        ],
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
        pendingHostUid: state.pendingHostUid,
        onViewHostProfile: state.isAuthenticated
            ? body.onViewHostProfile
            : null,
        onMessageHost: body.onMessageHost,
        messageFailure: body.messageFailure,
      ),
    };
  }
}

/// The top of the page: its photo, or its name on its color.
class OrganizerTopSection extends StatelessWidget {
  const OrganizerTopSection({
    super.key,
    required this.body,
    required this.bleed,
  });

  final OrganizerDetailBody body;

  /// Runs to the edges and up under the bar, as on a phone.
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    final page = body.state.page;
    final preview = body.state.isPreview;
    // Only the page knows its color, so until it is here a page without a
    // photo opens on grey, with the name where it will stay.
    if (body.opening case final opening?) {
      return page.coverUrl == null
          ? OrganizerOpeningHeader(page: page, bleed: bleed, preview: preview)
          : OrganizerPageCover.opening(opening, bleed: bleed);
    }
    return CatchSkeleton.content(
      enabled: body.loading,
      child: OrganizerHeroImage(page: page, bleed: bleed, preview: preview),
    );
  }
}

/// The top of a page that is still loading and has no photo: the heading on
/// the grey band that will take the organizer's color.
class OrganizerOpeningHeader extends StatelessWidget {
  const OrganizerOpeningHeader({
    super.key,
    required this.page,
    required this.bleed,
    required this.preview,
  });

  /// See [OrganizerPageHeader.preview].
  final bool preview;

  final OrganizerPage page;

  /// Runs to the edges and up under the bar, as on a phone.
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    final heading = OrganizerPageHeader(page: page, preview: preview);
    if (!bleed) {
      return CatchSurface(padding: CatchSurfacePadding.lg, child: heading);
    }
    return CatchSurface(
      block: CatchSurfaceBlock.band,
      color: CatchSurfaceColor.tile,
      padding: CatchSurfacePadding.lg,
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          SizedBox(
            height:
                MediaQuery.paddingOf(context).top +
                CatchTopBarTokens.controlExtent,
          ),
          heading,
        ],
      ),
    );
  }
}
