import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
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
/// run the cover and who they are across the page. Where two columns fit, what
/// a guest does here comes first and the rest stands beside it; on a narrower
/// page they stack in the same order.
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

  /// What a guest does here: follow, book the next date, pick a later one. On a
  /// page with two columns it is the first, and what the organizer is like
  /// stands beside it.
  static const _toDo = {
    OrganizerPageSection.follow,
    OrganizerPageSection.nextUp,
    OrganizerPageSection.links,
    OrganizerPageSection.moreDates,
  };

  @override
  Widget build(BuildContext context) {
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    const layout = OrganizerPageLayout.page;
    final sections = [...layout.hero, ...layout.rail, ...layout.main];
    final heading = OrganizerDetailSection(
      section: OrganizerPageSection.heading,
      body: this,
    );
    final top = OrganizerTopSection(body: this, bleed: compact);
    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) top else CatchPageBody.sections([top, heading]),
        CatchPageBody.sections(
          [
            if (compact) heading,
            for (final section in sections)
              if (_toDo.contains(section))
                OrganizerDetailSection(section: section, body: this),
          ],
          aside: [
            for (final section in sections)
              if (section != OrganizerPageSection.heading &&
                  !_toDo.contains(section))
                OrganizerDetailSection(section: section, body: this),
            // The ways out of a page built from public pages come after it.
            if (!state.page.isClaimed)
              OrganizerClaimSection(
                page: state.page,
                onClaim: onClaim,
                onReport: onReport,
              ),
          ],
        ),
      ],
    );
    if (compact) return page;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth:
              GeneratedCatchWebsiteTokens.profileContentMax +
              CatchRootScope.gutterOf(context) * 2,
        ),
        child: page,
      ),
    );
  }
}

/// One section of [body]'s page. The switch names them all, so a section
/// added to the shared layout has to be drawn here too. One the page has
/// nothing for draws nothing, and the page leaves no gap for it.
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
    if (!state.shows(section)) return const SizedBox.shrink();
    final page = state.page;
    final selectEvent = body.onEventSelected;
    final child = switch (section) {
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
    // What the tapped card said about them stays readable.
    final known =
        body.opening != null && section == OrganizerPageSection.heading;
    return CatchSkeleton.content(enabled: body.loading && !known, child: child);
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
          ? OrganizerColorHeader(
              page: page,
              color: CatchSurfaceColor.tile,
              bleed: bleed,
              preview: preview,
            )
          : OrganizerPageCover.opening(opening, bleed: bleed);
    }
    return CatchSkeleton.content(
      enabled: body.loading,
      child: OrganizerHeroImage(page: page, bleed: bleed, preview: preview),
    );
  }
}
