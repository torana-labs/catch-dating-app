import 'package:catch_dating_app/pages/memberships/host_membership_plans_section.dart';
import 'package:catch_dating_app/pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_about_section.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_events_section.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_rail_section.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

export 'package:catch_dating_app/pages/organizer/widgets/organizer_about_section.dart'
    show OrganizerHostMessageHandler, OrganizerHostProfileHandler;
export 'package:catch_dating_app/pages/organizer/widgets/organizer_events_section.dart'
    show OrganizerEventSelectionHandler;
export 'package:catch_dating_app/pages/organizer/widgets/organizer_identity_section.dart'
    show OrganizerFollowHandlers;
export 'package:catch_dating_app/pages/organizer/widgets/organizer_rail_section.dart'
    show OrganizerContactActionHandler;

/// Where the page is drawn: its own route, or inside the Host app as the
/// owner's read-only preview of what guests see.
enum OrganizerDetailPresentationMode { route, embeddedReadOnlyPreview }

/// The organiser page: one page model shared with the website's organiser
/// page, the same sections in the same order, and a section with nothing to
/// show leaves no gap. The cover, who they are, Follow and Share, the next
/// event, their profiles, Coming up, memberships (app only), What it's like,
/// Reviews and About.
///
/// A phone stacks them under a cover that bleeds to the edges. Wider windows
/// run the cover and who they are across the page, then the website's two
/// columns: a wide rail at the start with the next event and their profiles,
/// and the rest beside it. Below the expanded size class the columns stack
/// in the same order. It draws nothing of its own and reads no providers.
class OrganizerDetailBody extends StatelessWidget {
  const OrganizerDetailBody({
    super.key,
    required this.state,
    this.now,
    this.followHandlers = const OrganizerFollowHandlers(),
    this.onEventSelected,
    this.onViewHostProfile,
    this.onMessageHost,
    this.onContactSelected,
    this.presentationMode = OrganizerDetailPresentationMode.route,
  });

  final OrganizerDetailBodyState state;

  /// A fixed clock for the next event's countdown; null reads the time.
  final DateTime? now;
  final OrganizerFollowHandlers followHandlers;
  final OrganizerEventSelectionHandler? onEventSelected;
  final OrganizerHostProfileHandler? onViewHostProfile;
  final OrganizerHostMessageHandler? onMessageHost;
  final OrganizerContactActionHandler? onContactSelected;
  final OrganizerDetailPresentationMode presentationMode;

  @override
  Widget build(BuildContext context) {
    final organizer = state.organizer;
    final preview =
        presentationMode ==
        OrganizerDetailPresentationMode.embeddedReadOnlyPreview;
    final selectEvent = preview ? null : onEventSelected;
    final nextEvent = state.nextEvent;
    final followState = state.followState;
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;

    final identity = OrganizerIdentitySection(organizer: organizer);
    final follow = followState == null
        ? null
        : OrganizerFollowSection(
            state: followState,
            handlers: preview
                ? const OrganizerFollowHandlers()
                : followHandlers,
          );
    final nextUp = nextEvent == null
        ? null
        : OrganizerNextUpSection(
            event: nextEvent,
            now: now ?? DateTime.now(),
            onOpen: selectEvent == null ? null : () => selectEvent(nextEvent),
          );
    final socials = state.contactActions.isEmpty
        ? null
        : OrganizerSocialsSection(
            actions: state.contactActions,
            onSelected: preview ? null : onContactSelected,
          );
    final events = OrganizerEventsSection(
      organizerName: organizer.name,
      events: state.upcomingEvents,
      onEventSelected: selectEvent,
    );
    // Guests join plans from the page; hosts manage them in the Host app.
    final memberships = !preview && !state.isHost && state.isAuthenticated
        ? HostMembershipPlansSection(organizerId: organizer.id)
        : null;
    final moments = organizer.organizerPhotos.isEmpty
        ? null
        : OrganizerMomentsSection(organizer: organizer);
    final reviews = state.showReviews
        ? OrganizerRatingSection(
            organizer: organizer,
            reviews: state.reviews,
            currentUid: state.uid,
          )
        : null;
    final about = OrganizerAboutSection.hasContent(organizer)
        ? OrganizerAboutSection(
            organizer: organizer,
            messageableHostUids: state.messageableHostUids,
            isMessageHostPending: state.isMessageHostPending,
            onViewHostProfile: preview || !state.isAuthenticated
                ? null
                : onViewHostProfile,
            onMessageHost: preview ? null : onMessageHost,
          )
        : null;

    // Wider windows put Follow and Share beside who they are, at the
    // website's actions width; below expanded they stack under it.
    final head = follow == null
        ? identity
        : compact
        ? CatchStack(gap: CatchStackGap.g20, children: [identity, follow])
        : CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g40,
            align: CatchStackAlign.end,
            collapseBelow: CatchWindowSize.expanded,
            railWidth: CatchStackSize.wide,
            children: [identity, follow],
          );
    final side = [?nextUp, ?socials];
    final main = [events, ?memberships, ?moments, ?reviews, ?about];

    if (compact) {
      return CatchStack(
        gap: CatchStackGap.none,
        children: [
          OrganizerPageCover(organizer: organizer, bleed: true),
          CatchPageBody(
            child: CatchStack(
              gap: CatchStackGap.section,
              children: [head, ...side, ...main],
            ),
          ),
        ],
      );
    }

    final mainColumn = CatchStack(gap: CatchStackGap.section, children: main);
    return CatchPageBody(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: GeneratedCatchWebsiteTokens.profileContentMax,
          ),
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              OrganizerPageCover(organizer: organizer, bleed: false),
              head,
              if (side.isEmpty)
                mainColumn
              else
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g48,
                  collapseBelow: CatchWindowSize.expanded,
                  railSide: CatchStackPlacement.start,
                  railWidth: CatchStackSize.wide,
                  children: [
                    CatchStack(gap: CatchStackGap.g16, children: side),
                    mainColumn,
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [OrganizerDetailBody] as a sliver, for the Host app's read-only preview,
/// which sits in a scroll view of its own.
class OrganizerDetailSliverBody extends StatelessWidget {
  const OrganizerDetailSliverBody({
    super.key,
    required this.state,
    this.presentationMode = OrganizerDetailPresentationMode.route,
  });

  final OrganizerDetailBodyState state;
  final OrganizerDetailPresentationMode presentationMode;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: OrganizerDetailBody(
      state: state,
      presentationMode: presentationMode,
    ),
  );
}
