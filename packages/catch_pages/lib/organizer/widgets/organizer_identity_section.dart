import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_action_keys.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/organizer_transition_tags.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_draft.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the follow buttons do. The screen wires them to the follow
/// controller and sign-in; a preview leaves them null, which disables them.
@immutable
class OrganizerFollowHandlers {
  const OrganizerFollowHandlers({
    this.onFollow,
    this.onUnfollow,
    this.onSignIn,
    this.onToggleNotifications,
    this.onShare,
  });

  final VoidCallback? onFollow;
  final VoidCallback? onUnfollow;
  final VoidCallback? onSignIn;
  final VoidCallback? onToggleNotifications;
  final VoidCallback? onShare;
}

/// The page's cover: a past night's photo, or the organiser's format colour
/// until there is one. It bleeds to the edges on a phone in the board's
/// shape. On wider screens it runs rounded across the page at the website's
/// cover height, lower below the expanded size class. It keeps the explore
/// card's hero tag, so the card's picture grows into it.
class OrganizerPageCover extends StatelessWidget {
  const OrganizerPageCover({
    super.key,
    required this.organizerId,
    required this.name,
    required this.imageUrl,
    required this.bleed,
    this.color,
  });

  OrganizerPageCover.of(OrganizerPage page, {super.key, required this.bleed})
    : organizerId = page.organizerId,
      name = page.name,
      imageUrl = page.coverUrl,
      color = organizerPageCoverColor(page);

  /// The cover while the page loads: the picture on the card that was tapped,
  /// or a neutral tile, since only the page knows its format's color.
  OrganizerPageCover.opening(
    Organizer organizer, {
    super.key,
    required this.bleed,
  }) : organizerId = organizer.id,
       name = organizer.name,
       imageUrl = organizer.primaryOrganizerPhotoUrl,
       color = CatchNetworkImageColor.tile;

  final String organizerId;
  final String name;
  final String? imageUrl;

  /// Shown until the picture arrives, or when there is none.
  final CatchNetworkImageColor? color;
  final bool bleed;

  /// The board's cover shape, width over height.
  static const double aspect = 1.95;

  @override
  Widget build(BuildContext context) {
    final image = CatchNetworkImage(
      imageUrl ?? '',
      aspect: bleed ? aspect : null,
      corner: bleed ? CatchNetworkImageSize.none : CatchNetworkImageSize.lg,
      placeholder: color,
      semanticLabel: context.l10n.organizerPageCoverAlt(name: name),
    );
    final expanded =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
    return Hero(
      tag: organizerInteractionHeroTag(organizerId),
      child: bleed
          ? image
          : SizedBox(
              width: double.infinity,
              height: expanded
                  ? GeneratedCatchWebsiteTokens.profileCoverHeight
                  : GeneratedCatchWebsiteTokens.profileCompactCoverHeight,
              child: image,
            ),
    );
  }
}

/// What they run and where, then their name: the page's one heading.
class OrganizerHeading extends StatelessWidget {
  const OrganizerHeading({super.key, required this.page});

  final OrganizerPage page;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kicker = [
      ?OrganizerPageDraft.of(context)?.category,
      organizerPageCityLine(page),
    ].join(' · ');
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchText(kicker, variant: CatchTextVariant.labelKicker),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          align: CatchStackAlign.center,
          children: [
            Flexible(
              child: CatchText(page.name, variant: CatchTextVariant.pageTitle),
            ),
            if (page.verified)
              CatchIcon(CatchIcons.verified, label: l10n.organizerPageVerified),
          ],
        ),
      ],
    );
  }
}

/// The top of the page. With a photo, the photo, with their logo over its
/// foot, and the heading follows it. Without one, their format's color, and
/// the heading sits in it.
class OrganizerPageHero extends StatelessWidget {
  const OrganizerPageHero({super.key, required this.page, required this.bleed});

  final OrganizerPage page;
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    final logo = page.logoUrl;
    if (page.coverUrl == null) {
      final color = CatchSurfaceColor.values.firstWhere(
        (color) =>
            color.format ==
            switch (page.mainActivity) {
              final activity? => catchFormatForActivity(activity),
              null => CatchFormat.games,
            },
      );
      final heading = CatchStack(
        gap: CatchStackGap.g12,
        align: CatchStackAlign.start,
        children: [
          if (logo != null)
            CatchAvatar.system(
              size: CatchAvatarSize.xl,
              name: page.name,
              imageUrl: logo,
              variant: CatchAvatarVariant.square,
            ),
          OrganizerHeading(page: page),
        ],
      );
      if (!bleed) {
        return CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: color,
          child: heading,
        );
      }
      return CatchSurface(
        block: CatchSurfaceBlock.band,
        color: color,
        padding: CatchSurfacePadding.lg,
        child: Padding(
          padding: EdgeInsets.only(
            top:
                MediaQuery.paddingOf(context).top +
                CatchTopBarTokens.compactRowMinHeight +
                CatchSpacing.s4,
          ),
          child: heading,
        ),
      );
    }
    return OrganizerPageCover.of(page, bleed: bleed);
  }
}

/// The heading under a photo, what they say about themselves in a line, and
/// one line of numbers that each have data behind them.
class OrganizerIdentitySection extends StatelessWidget {
  const OrganizerIdentitySection({super.key, required this.page});

  final OrganizerPage page;

  @override
  Widget build(BuildContext context) {
    final draft = OrganizerPageDraft.of(context);
    final headline = draft?.headline;
    final nights = draft?.nightsHosted ?? 0;
    final rating = page.reviewSummary.rating;
    final claimed =
        page.claim == OrganizerPageClaim.claimed ||
        page.claim == OrganizerPageClaim.verified;
    final stats = [
      if (rating != null)
        '${rating.toStringAsFixed(1)} from ${page.reviewSummary.verifiedCount} reviews',
      if (page.followerCount > 0 && claimed) '${page.followerCount} followers',
      if (page.followerCount > 0 && !claimed)
        '${page.followerCount} waiting for the next event',
      if (nights > 0 && claimed) '$nights events hosted',
    ].map((stat) => stat.replaceAll(' ', '\u00A0')).join(' · ');
    return CatchStack(
      gap: CatchStackGap.g12,
      children: [
        if (page.coverUrl != null) OrganizerHeading(page: page),
        if (!claimed)
          const CatchText(
            'Unclaimed · Not affiliated with Outmore. Built from public pages.',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (!claimed)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            children: [
              CatchButton(
                label: 'Claim this page',
                variant: CatchButtonVariant.secondary,
                size: CatchButtonSize.sm,
                onPressed: () {},
              ),
              CatchButton(
                label: 'Report or remove',
                variant: CatchButtonVariant.quiet,
                size: CatchButtonSize.sm,
                onPressed: () {},
              ),
            ],
          ),
        if (headline != null) CatchText(headline),
        if (stats.isNotEmpty)
          CatchText(stats, variant: CatchTextVariant.labelAction),
      ],
    );
  }
}

/// Follow, with what it does under it until the guest follows; then the
/// notifications switch takes that line's place. Share is in the top bar.
class OrganizerFollowSection extends StatelessWidget {
  const OrganizerFollowSection({
    super.key,
    required this.state,
    required this.handlers,
    this.showsNote = true,
  });

  final OrganizerDetailFollowState state;
  final OrganizerFollowHandlers handlers;

  /// False when the empty calendar under it already says what Follow does.
  final bool showsNote;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = state.isMutating;
    final follows = state.isAuthenticated && state.isMember;
    final status = busy ? CatchButtonStatus.loading : CatchButtonStatus.idle;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        if (!state.isAuthenticated)
          CatchButton(
            label: l10n.organizerPageSignInToFollow,
            onPressed: handlers.onSignIn,
            fullWidth: true,
          )
        else if (follows)
          CatchButton(
            key: OrganizerActionKeys.leaveButton,
            label: l10n.organizerPageFollowing,
            leading: CatchIcon(CatchIcons.check),
            variant: CatchButtonVariant.secondary,
            status: status,
            onPressed: handlers.onUnfollow,
            fullWidth: true,
          )
        else
          CatchButton(
            key: OrganizerActionKeys.joinButton,
            label: l10n.organizerPageFollow,
            status: status,
            onPressed: handlers.onFollow,
            fullWidth: true,
          ),
        if (follows)
          OrganizerNotificationsRow(
            enabled: state.pushNotificationsEnabled,
            onToggle: busy || state.isPushMutating
                ? null
                : handlers.onToggleNotifications,
          )
        else if (showsNote)
          CatchText(
            l10n.organizerPageFollowNote,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}

/// The follower's switch for a phone notification when a new date opens.
class OrganizerNotificationsRow extends StatelessWidget {
  const OrganizerNotificationsRow({
    super.key,
    required this.enabled,
    required this.onToggle,
  });

  final bool enabled;

  /// Null while a change is on its way, which locks the switch.
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final title = context.l10n.organizerPageNotifications;
    final toggle = onToggle;
    return CatchIndexRow(
      title: title,
      density: CatchIndexRowSize.compact,
      trailing: CatchToggleInput(
        value: enabled,
        onChanged: toggle == null ? null : (_) => toggle(),
        semanticLabel: title,
        contractExemption: 'Organiser notifications on or off.',
      ),
      onTap: toggle,
    );
  }
}
