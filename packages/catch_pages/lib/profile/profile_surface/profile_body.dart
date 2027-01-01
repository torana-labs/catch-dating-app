// architecture: provider-free
import 'package:catch_connections/domain/swipe_extensions.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/profile/profile_surface/profile_reaction_action.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The one profile body: the Person view, the Cross Paths preview and the
/// profile preview all render it.
///
/// The photo with the name under it, then each [ProfileSectionData] as a
/// system section in the reading lane. Pure presentation over a [ProfileView]; real data is mapped
/// on via `profileViewFromCardContent`. When [onReact] is non-null every
/// reactable section shows like and comment controls; in read-only modes it
/// is null and the body is calm.
class ProfileBody extends StatelessWidget {
  const ProfileBody({
    super.key,
    required this.data,
    this.headerKey,
    this.onReact,
    this.scrollController,
    this.scrollPhysics,
    this.onLeadingOverscroll,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  static const scrollViewKey = ValueKey<String>('profile.surface.scroll');

  final ProfileView data;

  /// Marks the photo card, for a screen whose bar names the person once the
  /// card has scrolled away.
  final Key? headerKey;

  /// Non-null only where reacting is allowed: enables per-section like and
  /// comment.
  final ProfileReactionCallback? onReact;

  final ScrollController? scrollController;
  final ScrollPhysics? scrollPhysics;
  final ValueChanged<double>? onLeadingOverscroll;
  final bool reactionsEnabled;
  final bool reactionsPending;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<OverscrollNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            notification.overscroll < 0 &&
            notification.metrics.pixels <=
                notification.metrics.minScrollExtent) {
          onLeadingOverscroll?.call(notification.overscroll);
        }
        return false;
      },
      // The card scrolls the profile in its own pane.
      child: CatchPane(
        key: scrollViewKey,
        controller: scrollController,
        physics: scrollPhysics,
        child: CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          children: [
            ProfileHeader(
              key: headerKey,
              data: data,
              onReact: onReact,
              reactionsEnabled: reactionsEnabled,
              reactionsPending: reactionsPending,
            ),
            for (final section in data.sections)
              ProfileSection(
                section: section,
                onReact: onReact,
                reactionsEnabled: reactionsEnabled,
                reactionsPending: reactionsPending,
              ),
          ],
        ),
      ),
    );
  }
}

// ── Hero ──────────────────────────────────────────────────────────────────────

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.data,
    this.onReact,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  final ProfileView data;
  final ProfileReactionCallback? onReact;
  final bool reactionsEnabled;
  final bool reactionsPending;

  @override
  Widget build(BuildContext context) {
    final kicker = data.kicker?.trim();
    final meta = data.metaLine?.trim();
    return CatchStack(
      children: [
        ProfilePhotoCard(
          url: data.heroPhotoUrl,
          reaction: data.heroReaction,
          onReact: onReact,
          reactionsEnabled: reactionsEnabled,
          reactionsPending: reactionsPending,
        ),
        CatchStack(
          gap: CatchStackGap.g4,
          children: [
            if (kicker != null && kicker.isNotEmpty)
              CatchText(kicker, variant: CatchTextVariant.labelKicker),
            Semantics(
              header: true,
              child: CatchText(
                context.l10n.swipesCatchProfileViewTextNameAge(
                  name: data.name,
                  age: data.age,
                ),
                variant: CatchTextVariant.displaySection,
              ),
            ),
            if (meta != null && meta.isNotEmpty)
              CatchText(
                meta,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
      ],
    );
  }
}

/// One photo of a profile. It fills its card to the round corners, with the
/// like and comment controls on it while reacting is allowed.
class ProfilePhotoCard extends StatelessWidget {
  const ProfilePhotoCard({
    super.key,
    required this.url,
    this.reaction,
    this.onReact,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  final String? url;
  final ProfileReactionTarget? reaction;
  final ProfileReactionCallback? onReact;
  final bool reactionsEnabled;
  final bool reactionsPending;

  @override
  Widget build(BuildContext context) {
    final reaction = this.reaction;
    final onReact = this.onReact;
    return AspectRatio(
      aspectRatio: CatchAspectRatio.portrait4x5,
      child: CatchPosterImage(
        media: ProfilePhoto(url: url),
        mediaOverlay: onReact == null || reaction == null
            ? null
            : Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: CatchInsets.contentDense,
                  child: ProfileReactionAction(
                    target: reaction,
                    onReact: onReact,
                    style: ProfileReactionActionVariant.overlay,
                    enabled: reactionsEnabled,
                    isPending: reactionsPending,
                  ),
                ),
              ),
      ),
    );
  }
}

/// A profile photo, graded, or the system image fallback when there is none.
class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({super.key, required this.url});

  /// A network URL or a bundled asset path.
  final String? url;

  @override
  Widget build(BuildContext context) {
    // The page behind a profile photo is the plain ground, so an empty photo
    // takes the tile colour: otherwise its box disappears.
    final fallback = CatchImageFallbackSurface(
      backgroundColor: CatchTokens.of(context).tile,
      icon: CatchIcons.person,
    );
    final photo = url?.trim();
    if (photo == null || photo.isEmpty) return fallback;
    return CatchGradedImage(
      child: CatchNetworkImage(photo, errorBuilder: (_, _, _) => fallback),
    );
  }
}

// ── Sections ──────────────────────────────────────────────────────────────────

class ProfileSection extends StatelessWidget {
  const ProfileSection({
    super.key,
    required this.section,
    this.onReact,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  final ProfileSectionData section;
  final ProfileReactionCallback? onReact;
  final bool reactionsEnabled;
  final bool reactionsPending;

  @override
  Widget build(BuildContext context) {
    // A photo carries its reaction control over the image.
    if (section case final ProfilePhotoSectionData photo) {
      return ProfilePhotoSection(
        section: photo,
        onReact: onReact,
        reactionsEnabled: reactionsEnabled,
        reactionsPending: reactionsPending,
      );
    }

    final reaction = section.reaction;
    final reactionRow = onReact == null || reaction == null
        ? null
        : ProfileReactionAction(
            target: reaction,
            onReact: onReact!,
            enabled: reactionsEnabled,
            isPending: reactionsPending,
          );

    return switch (section) {
      ProfileCompatibilitySectionData s => ProfileCompatibilitySection(
        section: s,
        reaction: reactionRow,
      ),
      ProfilePromptSectionData s => ProfilePromptSection(
        section: s,
        reaction: reactionRow,
      ),
      ProfileFactsSectionData s => ProfileFactsSection(
        section: s,
        reaction: reactionRow,
      ),
      ProfilePhotoSectionData() => const SizedBox.shrink(),
    };
  }
}

/// "What you have in common": the reasons, then the confidence signals as tags.
class ProfileCompatibilitySection extends StatelessWidget {
  const ProfileCompatibilitySection({
    super.key,
    required this.section,
    this.reaction,
  });

  final ProfileCompatibilitySectionData section;
  final Widget? reaction;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: section.title,
      children: [
        CatchStack(
          children: [
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                for (final reason in section.reasons)
                  CatchText(reason, variant: CatchTextVariant.bodyLead),
              ],
            ),
            if (section.confidence.isNotEmpty)
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                wrap: true,
                children: [
                  for (final signal in section.confidence)
                    CatchChip.tag(label: signal),
                ],
              ),
            ?reaction,
          ],
        ),
      ],
    );
  }
}

/// A prompt: the question as the title, the answer as lead text.
class ProfilePromptSection extends StatelessWidget {
  const ProfilePromptSection({super.key, required this.section, this.reaction});

  final ProfilePromptSectionData section;
  final Widget? reaction;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: section.question,
      children: [
        CatchStack(
          children: [
            CatchText(section.answer, variant: CatchTextVariant.bodyLead),
            ?reaction,
          ],
        ),
      ],
    );
  }
}

/// Details and lifestyle: one row per fact.
class ProfileFactsSection extends StatelessWidget {
  const ProfileFactsSection({super.key, required this.section, this.reaction});

  final ProfileFactsSectionData section;
  final Widget? reaction;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: section.title,
      children: [
        for (final fact in section.facts)
          CatchIndexRow(
            title: fact.text,
            icon: fact.icon,
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
        ?reaction,
      ],
    );
  }
}

/// A standalone photo with its prompt caption underneath.
class ProfilePhotoSection extends StatelessWidget {
  const ProfilePhotoSection({
    super.key,
    required this.section,
    this.onReact,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  final ProfilePhotoSectionData section;
  final ProfileReactionCallback? onReact;
  final bool reactionsEnabled;
  final bool reactionsPending;

  @override
  Widget build(BuildContext context) {
    final caption = section.caption?.trim();
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        ProfilePhotoCard(
          url: section.imageUrl,
          reaction: section.reaction,
          onReact: onReact,
          reactionsEnabled: reactionsEnabled,
          reactionsPending: reactionsPending,
        ),
        if (caption != null && caption.isNotEmpty)
          CatchText(
            caption,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}
