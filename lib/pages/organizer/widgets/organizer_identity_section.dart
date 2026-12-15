import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/pages/organizer/organizer_action_keys.dart';
import 'package:catch_dating_app/pages/organizer/organizer_authority_badge.dart';
import 'package:catch_dating_app/pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_dating_app/pages/organizer/organizer_transition_tags.dart';
import 'package:catch_dating_app/pages/organizer/widgets/organizer_page_copy.dart';
import 'package:catch_l10n/l10n.dart';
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
    required this.organizer,
    required this.bleed,
  });

  final Organizer organizer;
  final bool bleed;

  /// The board's cover shape, width over height.
  static const double aspect = 1.95;

  @override
  Widget build(BuildContext context) {
    final image = CatchNetworkImage(
      organizer.primaryOrganizerPhotoUrl ?? '',
      aspect: bleed ? aspect : null,
      corner: bleed ? CatchNetworkImageSize.none : CatchNetworkImageSize.lg,
      placeholder: organizerPageCoverColor(organizer),
      semanticLabel: context.l10n.organizerPageCoverAlt(name: organizer.name),
    );
    final expanded =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
    return Hero(
      tag: organizerInteractionHeroTag(organizer.id),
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

/// Who they are: the logo, the name with its verified seal (or how far the
/// listing has got when it is not verified), where they are and their
/// handle, and one line of numbers that each have data behind them.
class OrganizerIdentitySection extends StatelessWidget {
  const OrganizerIdentitySection({super.key, required this.organizer});

  final Organizer organizer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final verified = organizerPageVerified(organizer);
    final place = organizerPagePlaceLine(organizer);
    final stats = organizerPageStatsLine(organizer, l10n);
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    return CatchStack(
      align: CatchStackAlign.start,
      children: [
        CatchAvatar.system(
          size: CatchAvatarSize.xl,
          name: organizer.name,
          imageUrl: organizer.logoPhotoUrl,
          variant: CatchAvatarVariant.square,
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          align: CatchStackAlign.center,
          children: [
            Flexible(
              child: CatchText(
                organizer.name,
                variant: compact
                    ? CatchTextVariant.pageTitle
                    : CatchTextVariant.displayLg,
              ),
            ),
            if (verified)
              CatchIcon(CatchIcons.verified, label: l10n.organizerPageVerified),
          ],
        ),
        if (!verified)
          OrganizerAuthorityBadge(
            state: organizer.organizerAuthority.trustState,
          ),
        if (place.isNotEmpty)
          CatchText(
            place,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (stats.isNotEmpty)
          CatchText(stats, variant: CatchTextVariant.labelAction),
      ],
    );
  }
}

/// Follow and Share side by side, the note on what following does under
/// them, and the notifications switch once the guest follows. A guest who
/// is not signed in gets Sign in to follow.
class OrganizerFollowSection extends StatelessWidget {
  const OrganizerFollowSection({
    super.key,
    required this.state,
    required this.handlers,
  });

  final OrganizerDetailFollowState state;
  final OrganizerFollowHandlers handlers;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = state.isMutating;
    final follow = !state.isAuthenticated
        ? CatchButton(
            label: l10n.organizerPageSignInToFollow,
            onPressed: handlers.onSignIn,
            fullWidth: true,
          )
        : state.isMember
        ? CatchButton(
            key: OrganizerActionKeys.leaveButton,
            label: l10n.organizerPageFollowing,
            leading: CatchIcon(CatchIcons.check),
            variant: CatchButtonVariant.secondary,
            status: busy ? CatchButtonStatus.loading : CatchButtonStatus.idle,
            onPressed: handlers.onUnfollow,
            fullWidth: true,
          )
        : CatchButton(
            key: OrganizerActionKeys.joinButton,
            label: l10n.organizerPageFollow,
            status: busy ? CatchButtonStatus.loading : CatchButtonStatus.idle,
            onPressed: handlers.onFollow,
            fullWidth: true,
          );
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          equal: true,
          children: [
            follow,
            CatchButton(
              label: l10n.organizerPageShare,
              leading: CatchIcon(CatchIcons.share),
              variant: CatchButtonVariant.secondary,
              onPressed: handlers.onShare,
              fullWidth: true,
            ),
          ],
        ),
        CatchText(
          l10n.organizerPageFollowNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        if (state.isAuthenticated && state.isMember)
          OrganizerNotificationsRow(
            enabled: state.pushNotificationsEnabled,
            onToggle: busy || state.isPushMutating
                ? null
                : handlers.onToggleNotifications,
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
