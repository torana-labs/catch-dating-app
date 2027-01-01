import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/profile/profile_surface/profile_body.dart';
import 'package:catch_pages/profile/profile_surface/profile_reaction_action.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_pages/profile/profile_surface/profile_view_mapper.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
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

    final view = profileViewFromPublicProfile(
      profile,
      l10n: context.l10n,
      viewerProfile: viewerProfile,
      sharedRunTitle: sharedRunTitle,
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

/// The profile while it is read: a photo, a fact or two and a few prompts.
class ProfileSurfaceSkeleton extends StatelessWidget {
  const ProfileSurfaceSkeleton({super.key});

  @override
  Widget build(BuildContext context) => CatchSkeleton.content(
    child: ProfileBody(
      data: ProfileView(
        name: CatchSkeleton.samplePersonName,
        age: 30,
        metaLine: CatchSkeleton.sampleMetadataText,
        sections: [
          for (final answer in const [
            '${CatchSkeleton.sampleSupportingText} ${CatchSkeleton.sampleDescriptionText}',
            CatchSkeleton.sampleDescriptionText,
            CatchSkeleton.sampleSupportingText,
          ])
            ProfilePromptSectionData(
              question: CatchSkeleton.sampleRecordTitle,
              answer: answer,
            ),
        ],
      ),
    ),
  );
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
