import 'package:catch_consumer_app/catches/shared/profile_surface/profile_body.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_card_content.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_reaction_action.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_view_mapper.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum ProfileSurfaceMode { catches, preview, publicProfile }

/// The single shared profile shell. Renders the flagship [ProfileBody] for
/// all three modes; only [ProfileSurfaceMode.catches] is reactable (per-section
/// like + comment), so preview / public profile read calm and affordance-free.
class ProfileSurface extends StatelessWidget {
  const ProfileSurface({
    super.key,
    required this.profile,
    this.mode = ProfileSurfaceMode.preview,
    this.headerKey,
    this.scrollController,
    this.scrollPhysics,
    this.onLeadingOverscroll,
    this.onReact,
    this.viewerProfile,
    this.sharedRunTitle,
    this.reactionsEnabled = true,
    this.reactionsPending = false,
  });

  final PublicProfile profile;
  final ProfileSurfaceMode mode;

  /// See [ProfileBody.headerKey].
  final Key? headerKey;
  final ScrollController? scrollController;
  final ScrollPhysics? scrollPhysics;
  final ValueChanged<double>? onLeadingOverscroll;
  final ProfileReactionCallback? onReact;
  final UserProfile? viewerProfile;
  final String? sharedRunTitle;
  final bool reactionsEnabled;
  final bool reactionsPending;

  @override
  Widget build(BuildContext context) {
    final effectiveOnReact = mode == ProfileSurfaceMode.catches
        ? onReact
        : null;

    final content = ProfileCardContent.fromProfile(
      profile,
      l10n: context.l10n,
      viewerProfile: viewerProfile,
      sharedRunTitle: sharedRunTitle,
    );
    final view = profileViewFromCardContent(
      content,
      l10n: context.l10n,
      name: profile.name,
      age: profile.age,
      kicker: _kicker(context.l10n, sharedRunTitle),
      kickerActivity: ActivityKind.socialRun,
      metaLine: _metaLine(profile),
    );

    return Semantics(
      label: context.l10n.swipesProfileSurfaceLabelProfileOfNameAge(
        name: profile.name,
        age: profile.age,
      ),
      hint: _semanticHint(mode),
      child: ProfileBody(
        data: view,
        headerKey: headerKey,
        onReact: effectiveOnReact,
        scrollController: scrollController,
        scrollPhysics: scrollPhysics,
        onLeadingOverscroll: onLeadingOverscroll,
        reactionsEnabled: reactionsEnabled,
        reactionsPending: reactionsPending,
      ),
    );
  }
}

/// Content-shaped placeholder for the profile body.
class ProfileSurfaceSkeleton extends StatelessWidget {
  const ProfileSurfaceSkeleton({super.key});

  static const scrollViewKey = ValueKey<String>('profile.surface.skeleton');

  @override
  Widget build(BuildContext context) {
    // It stands in for the profile, so it scrolls in its own pane as the
    // profile does.
    return CatchPane(
      key: scrollViewKey,
      child: CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              AspectRatio(
                aspectRatio: CatchAspectRatio.portrait4x5,
                child: CatchSkeleton.box(
                  width: double.infinity,
                  height: double.infinity,
                  radius: CatchRadius.md,
                ),
              ),
              CatchSkeleton.text(width: CatchLayout.skeletonTextTitleWidth),
              CatchSkeleton.text(width: CatchLayout.skeletonTextShortWidth),
            ],
          ),
          for (final lines in const [3, 2, 4])
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchSkeleton.text(width: CatchLayout.skeletonTextTitleWidth),
                CatchSkeleton.textBlock(lines: lines),
              ],
            ),
        ],
      ),
    );
  }
}

String? _kicker(AppLocalizations l10n, String? sharedRunTitle) {
  final title = sharedRunTitle?.trim();
  if (title == null || title.isEmpty) return null;
  return l10n.profileWasAtEvent(eventTitle: title);
}

String? _metaLine(PublicProfile profile) {
  final parts = <String>[
    ?_trimToNull(profile.occupation),
    ?_trimToNull(cityLabel(profile.city)),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

String? _trimToNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}

String _semanticHint(ProfileSurfaceMode mode) {
  return switch (mode) {
    ProfileSurfaceMode.catches =>
      'Scroll to read the full profile. Like or comment on a section, or pass with the floating close button.',
    ProfileSurfaceMode.preview =>
      'Preview how your profile appears to other runners. Scroll to read the full profile.',
    ProfileSurfaceMode.publicProfile =>
      'Scroll to read the full public profile.',
  };
}
