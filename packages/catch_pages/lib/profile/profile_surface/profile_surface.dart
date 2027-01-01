import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/profile/profile_surface/profile_body.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_pages/profile/profile_surface/profile_view_mapper.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Somebody's profile as others see it, wherever it shows.
class ProfileSurface extends StatelessWidget {
  const ProfileSurface({
    super.key,
    required this.profile,
    this.headerKey,
    this.viewerProfile,
    this.sharedRunTitle,
  });

  final PublicProfile profile;

  /// See [ProfileBody.headerKey].
  final Key? headerKey;
  final UserProfile? viewerProfile;
  final String? sharedRunTitle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.swipesProfileSurfaceLabelProfileOfNameAge(
        name: profile.name,
        age: profile.age,
      ),
      child: ProfileBody(
        headerKey: headerKey,
        data: profileViewFromPublicProfile(
          profile,
          l10n: context.l10n,
          viewerProfile: viewerProfile,
          sharedRunTitle: sharedRunTitle,
        ),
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
