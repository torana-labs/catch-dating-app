// architecture: provider-free
import 'package:catch_dating_app/swipes/shared/profile_surface/profile_reaction_action.dart';
import 'package:catch_dating_app/swipes/shared/profile_surface/profile_view.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The one profile body: the Person view, the Cross Paths preview and the
/// profile preview all render it.
///
/// A polaroid hero, then each [ProfileSectionData] as a system section in the
/// reading lane. Pure presentation over a [ProfileView]; real data is mapped
/// on via `profileViewFromCardContent`. When [onReact] is non-null every
/// reactable section shows like and comment controls; in read-only modes it
/// is null and the body is calm.
class ProfileBody extends StatelessWidget {
  const ProfileBody({
    super.key,
    required this.data,
    this.onReact,
    this.scrollController,
    this.scrollPhysics,
    this.onLeadingOverscroll,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  static const scrollViewKey = ValueKey<String>('profile.surface.scroll');

  final ProfileView data;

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
    final activity = data.kickerActivity == null
        ? null
        : ActivityPalette.resolve(context, data.kickerActivity!);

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
      child: CatchPageBody.screen(
        key: scrollViewKey,
        lane: CatchPageBodySize.reading,
        controller: scrollController,
        physics: scrollPhysics,
        children: [
          ProfileHeader(
            data: data,
            accent: activity?.accent,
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
    );
  }
}

// ── Hero ──────────────────────────────────────────────────────────────────────

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.data,
    this.accent,
    this.onReact,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  final ProfileView data;
  final Color? accent;
  final ProfileReactionCallback? onReact;
  final bool reactionsEnabled;
  final bool reactionsPending;

  @override
  Widget build(BuildContext context) {
    final reaction = data.heroReaction;
    final age = data.age;

    return CatchPolaroid(
      media: ProfilePhoto(url: data.heroPhotoUrl),
      mediaOverlay: onReact != null && reaction != null
          ? ProfileReactionOverlay(
              child: ProfileReactionAction(
                target: reaction,
                onReact: onReact!,
                style: ProfileReactionActionVariant.overlay,
                enabled: reactionsEnabled,
                isPending: reactionsPending,
              ),
            )
          : null,
      kicker: data.kicker,
      accentColor: accent,
      name: age == null
          ? data.name
          : context.l10n.swipesCatchProfileViewTextNameAge(
              name: data.name,
              age: age,
            ),
      meta: data.metaLine,
    );
  }
}

/// A profile photo, graded, or the system image fallback when there is none.
class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({super.key, required this.url, this.aspect});

  /// A network URL or a bundled asset path.
  final String? url;

  /// Width over height; null fills the parent, as the polaroid hero does.
  final double? aspect;

  @override
  Widget build(BuildContext context) {
    final photo = url?.trim();
    if (photo == null || photo.isEmpty) {
      final fallback = CatchImageFallbackSurface(icon: CatchIcons.person);
      return aspect == null
          ? fallback
          : AspectRatio(aspectRatio: aspect!, child: fallback);
    }
    return CatchGradedImage(
      child: CatchNetworkImage(
        photo,
        aspect: aspect,
        errorBuilder: (context, _, _) =>
            CatchImageFallbackSurface(icon: CatchIcons.person),
      ),
    );
  }
}

/// Places a reaction control in the top end corner of a photo.
class ProfileReactionOverlay extends StatelessWidget {
  const ProfileReactionOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.topEnd,
      child: Padding(padding: CatchInsets.contentDense, child: child),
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
      ProfileRunningSectionData s => ProfileRunningSection(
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

/// "Why you might click": the reasons, then the confidence signals as tags.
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
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            for (final reason in section.reasons)
              CatchText(reason, variant: CatchTextVariant.bodyLead),
          ],
        ),
        if (section.confidence.isNotEmpty)
          ProfileTagWrap(
            children: [
              for (final signal in section.confidence)
                CatchChip.tag(label: signal),
            ],
          ),
        ?reaction,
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
      dividers: CatchSectionPlacement.none,
      children: [
        CatchText(section.answer, variant: CatchTextVariant.bodyLead),
        ?reaction,
      ],
    );
  }
}

/// Running: pace and distance, then when and why, then tags.
class ProfileRunningSection extends StatelessWidget {
  const ProfileRunningSection({
    super.key,
    required this.section,
    this.reaction,
  });

  final ProfileRunningSectionData section;
  final Widget? reaction;

  @override
  Widget build(BuildContext context) {
    final notes = [...section.reasons, ...section.times];
    return CatchSection(
      title: context.l10n.swipesCatchProfileViewVisiblecopyRunningRhythm,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchMetricSection(
          items: [
            CatchMetricValue(
              value: section.pace,
              label: context.l10n.swipesCatchProfileViewLabelPace,
            ),
            CatchMetricValue(
              value: section.distance,
              label: context.l10n.swipesCatchProfileViewLabelDistance,
            ),
          ],
        ),
        if (notes.isNotEmpty)
          CatchText(
            notes.join(' · '),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (section.tags.isNotEmpty)
          ProfileTagWrap(
            children: [
              for (final tag in section.tags) CatchChip.tag(label: tag),
            ],
          ),
        ?reaction,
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
          CatchIndexRow(title: fact.text, icon: fact.icon, onTap: null),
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
    final reaction = section.reaction;
    final caption = section.caption?.trim();
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        Stack(
          children: [
            ProfilePhoto(
              url: section.imageUrl,
              aspect: CatchAspectRatio.portrait4x5,
            ),
            if (onReact != null && reaction != null)
              Positioned.fill(
                child: ProfileReactionOverlay(
                  child: ProfileReactionAction(
                    target: reaction,
                    onReact: onReact!,
                    style: ProfileReactionActionVariant.overlay,
                    enabled: reactionsEnabled,
                    isPending: reactionsPending,
                  ),
                ),
              ),
          ],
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

/// Tags that wrap onto as many lines as they need.
class ProfileTagWrap extends StatelessWidget {
  const ProfileTagWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      wrap: true,
      children: children,
    );
  }
}
