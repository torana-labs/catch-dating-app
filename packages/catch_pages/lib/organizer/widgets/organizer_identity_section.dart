import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_action_keys.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/organizer_transition_tags.dart';
import 'package:catch_pages/organizer/widgets/organizer_page_copy.dart';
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
  });

  final VoidCallback? onFollow;
  final VoidCallback? onUnfollow;
  final VoidCallback? onSignIn;
  final VoidCallback? onToggleNotifications;
}

/// The page's cover: a past night's photo, or the organizer's format color
/// until there is one. It bleeds to the edges on a phone in the board's
/// shape. On wider screens it runs rounded across the page at the website's
/// cover height, lower below the expanded size class. It keeps the explore
/// card's hero tag, so the card's picture grows into it.
class OrganizerPageCover extends StatelessWidget {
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

/// Their logo, what they are and where, then their name with its verified
/// seal: the page's one heading.
class OrganizerPageHeader extends StatelessWidget {
  const OrganizerPageHeader({super.key, required this.page});

  final OrganizerPage page;

  @override
  Widget build(BuildContext context) {
    final logo = page.logoUrl;
    return CatchStack(
      align: CatchStackAlign.start,
      children: [
        if (logo != null)
          CatchAvatar.system(
            size: CatchAvatarSize.xl,
            name: page.name,
            imageUrl: logo,
            variant: CatchAvatarVariant.square,
          ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              organizerPageKicker(page),
              variant: CatchTextVariant.labelKicker,
            ),
            CatchScreenTitleMarker(
              child: CatchText(
                page.name,
                variant: CatchTextVariant.pageTitle,
                trailing: page.verified
                    ? CatchIcon(
                        CatchIcons.verified,
                        size: CatchIconSize.lg,
                        label: context.l10n.organizerPageVerified,
                      )
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The top of the page. With a photo, the photo, and the heading follows it.
/// Without one, their format's color, and the heading sits in it.
class OrganizerHeroImage extends StatelessWidget {
  const OrganizerHeroImage({
    super.key,
    required this.page,
    required this.bleed,
  });

  final OrganizerPage page;

  /// Runs to the edges and up under the bar, as on a phone.
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    if (page.coverUrl != null) return OrganizerPageCover.of(page, bleed: bleed);
    final format = organizerPageFormat(page);
    final color = CatchSurfaceColor.values.firstWhere(
      (color) => color.format == format,
    );
    final heading = OrganizerPageHeader(page: page);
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
      // The color runs up under the status bar and the floating top bar.
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          SizedBox(
            height:
                MediaQuery.paddingOf(context).top +
                CatchTopBarTokens.compactRowMinHeight,
          ),
          heading,
        ],
      ),
    );
  }
}

/// The heading under a photo, what an unclaimed page is and the ways out of
/// it, the women-led label, their line about themselves, and one line of numbers that each have
/// data behind them.
class OrganizerIdentitySection extends StatelessWidget {
  const OrganizerIdentitySection({
    super.key,
    required this.page,
    this.onClaim,
    this.onReport,
  });

  final OrganizerPage page;

  /// Starts the claim on the website; only an unclaimed page offers it.
  final VoidCallback? onClaim;

  /// Opens the form to correct or take down an unclaimed page.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stats = organizerPageStatsLine(page, l10n);
    return CatchStack(
      children: [
        if (page.coverUrl != null) OrganizerPageHeader(page: page),
        if (!page.isClaimed) ...[
          CatchText(
            l10n.organizerPageUnclaimed(brand: Brand.name),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              if (page.claimPath != null)
                CatchButton(
                  label: l10n.organizerPageClaim,
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  onPressed: onClaim,
                ),
              CatchButton(
                label: l10n.organizerPageReport,
                variant: CatchButtonVariant.quiet,
                size: CatchButtonSize.sm,
                onPressed: onReport,
              ),
            ],
          ),
        ],
        if (page.womenLed)
          // The badge is as wide as its words, not the page.
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CatchBadge(
              label: l10n.organizerPageWomenLed,
              tone: CatchBadgeTone.brand,
            ),
          ),
        if (page.headline case final headline? when headline.isNotEmpty)
          CatchText(headline),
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
      end: CatchRowEnd.control(
        CatchToggleInput(
          value: enabled,
          onChanged: toggle == null ? null : (_) => toggle(),
          semanticLabel: title,
          contractExemption: 'Organizer notifications on or off.',
        ),
      ),
      onTap: toggle,
    );
  }
}
