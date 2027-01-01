// architecture: provider-free
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The one profile body: the Person view, the Cross Paths preview and the
/// profile preview all render it.
///
/// The photo with the name under it, then each [ProfileSectionData] as a
/// system section in the reading lane. Pure presentation over a [ProfileView];
/// real data is mapped on via `profileViewFromPublicProfile`.
class ProfileBody extends StatelessWidget {
  const ProfileBody({super.key, required this.data, this.headerKey});

  static const scrollViewKey = ValueKey<String>('profile.surface.scroll');

  final ProfileView data;

  /// Marks the photo card, for a screen whose bar names the person once the
  /// card has scrolled away.
  final Key? headerKey;

  @override
  Widget build(BuildContext context) {
    // The card scrolls the profile in its own pane.
    return CatchPane(
      key: scrollViewKey,
      child: CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [
          ProfileHeader(key: headerKey, data: data),
          for (final section in data.sections) ProfileSection(section: section),
        ],
      ),
    );
  }
}

// ── Hero ──────────────────────────────────────────────────────────────────────

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.data});

  final ProfileView data;

  @override
  Widget build(BuildContext context) {
    final kicker = data.kicker?.trim();
    final meta = data.metaLine?.trim();
    return CatchStack(
      children: [
        ProfilePhotoCard(url: data.heroPhotoUrl),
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

/// One photo of a profile. It fills its card to the round corners.
class ProfilePhotoCard extends StatelessWidget {
  const ProfilePhotoCard({super.key, required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: CatchAspectRatio.portrait4x5,
    child: CatchPosterImage(media: ProfilePhoto(url: url)),
  );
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
  const ProfileSection({super.key, required this.section});

  final ProfileSectionData section;

  @override
  Widget build(BuildContext context) => switch (section) {
    final ProfileCompatibilitySectionData section =>
      ProfileCompatibilitySection(section: section),
    final ProfilePromptSectionData section => ProfilePromptSection(
      section: section,
    ),
    final ProfileFactsSectionData section => ProfileFactsSection(
      section: section,
    ),
    final ProfilePhotoSectionData section => ProfilePhotoSection(
      section: section,
    ),
  };
}

/// "What you have in common": the reasons, then what backs them up.
class ProfileCompatibilitySection extends StatelessWidget {
  const ProfileCompatibilitySection({super.key, required this.section});

  final ProfileCompatibilitySectionData section;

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
              CatchText(
                section.confidence.join(' · '),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
      ],
    );
  }
}

/// A prompt: the question as the title, the answer as lead text.
class ProfilePromptSection extends StatelessWidget {
  const ProfilePromptSection({super.key, required this.section});

  final ProfilePromptSectionData section;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: section.question,
      children: [CatchText(section.answer, variant: CatchTextVariant.bodyLead)],
    );
  }
}

/// Details and lifestyle: one row per fact.
class ProfileFactsSection extends StatelessWidget {
  const ProfileFactsSection({super.key, required this.section});

  final ProfileFactsSectionData section;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: section.title,
      children: [
        for (final fact in section.facts)
          CatchFactRow(label: fact.label, value: fact.value),
      ],
    );
  }
}

/// A standalone photo with its prompt caption underneath.
class ProfilePhotoSection extends StatelessWidget {
  const ProfilePhotoSection({super.key, required this.section});

  final ProfilePhotoSectionData section;

  @override
  Widget build(BuildContext context) {
    final caption = section.caption?.trim();
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        ProfilePhotoCard(url: section.imageUrl),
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
