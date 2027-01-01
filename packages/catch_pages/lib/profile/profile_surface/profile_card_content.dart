import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef ProfileCardFact = ({IconData icon, String text});
typedef ProfileCardPhoto = ({String url, PhotoPromptAnswer? prompt});

class ProfileCardContent {
  const ProfileCardContent({
    required this.primaryPhoto,
    required this.additionalPhotos,
    required this.attributes,
    required this.lifestyle,
    required this.relationshipGoal,
    required this.profilePrompts,
    required this.insights,
  });

  factory ProfileCardContent.fromProfile(
    PublicProfile profile, {
    required AppLocalizations l10n,
    UserProfile? viewerProfile,
    String? sharedRunTitle,
  }) {
    final photos = profile.effectiveProfilePhotos;
    final occupation = _trimToNull(profile.occupation);
    final company = _trimToNull(profile.company);

    final attributes = <ProfileCardFact>[
      if (profile.height != null)
        (
          icon: CatchIcons.measure,
          text: l10n.swipesProfileCardContentTextHeightCm(
            height: profile.height!,
          ),
        ),
      if (occupation != null)
        (
          icon: CatchIcons.work,
          text: company != null
              ? l10n.swipesProfileCardContentTextOccupationAtCompany(
                  occupation: occupation,
                  company: company,
                )
              : occupation,
        ),
      if (profile.education != null)
        (icon: CatchIcons.education, text: profile.education!.label),
      if (profile.religion != null)
        (icon: CatchIcons.support, text: profile.religion!.label),
      if (profile.languages.isNotEmpty)
        (
          icon: CatchIcons.language,
          text: profile.languages.map((language) => language.label).join(', '),
        ),
    ];

    final lifestyle = <ProfileCardFact>[
      if (profile.drinking != null)
        (
          icon: CatchIcons.drinks,
          text: l10n.profileLifestyleFact(
            topic: l10n.safetySettingsScreenTitleProfileAnswerDrinking,
            answer: profile.drinking!.label,
          ),
        ),
      if (profile.smoking != null)
        (
          icon: CatchIcons.smokeFree,
          text: l10n.profileLifestyleFact(
            topic: l10n.safetySettingsScreenTitleProfileAnswerSmoking,
            answer: profile.smoking!.label,
          ),
        ),
      if (profile.workout != null)
        (
          icon: CatchIcons.fitness,
          text: l10n.profileLifestyleFact(
            topic: l10n.userProfileSelfProfileEditTabStateLabelWorkout,
            answer: profile.workout!.label,
          ),
        ),
      if (profile.diet != null)
        (
          icon: CatchIcons.sustainability,
          text: l10n.profileLifestyleFact(
            topic: l10n.userProfileSelfProfileEditTabStateLabelDiet,
            answer: profile.diet!.label,
          ),
        ),
      if (profile.children != null)
        (
          icon: CatchIcons.kids,
          text: l10n.profileLifestyleFact(
            topic: l10n.safetySettingsScreenTitleProfileAnswerChildren,
            answer: profile.children!.label,
          ),
        ),
    ];

    final additionalPhotos = photos.indexed
        .skip(1)
        .map((photo) => (url: photo.$2.url, prompt: photo.$2.prompt))
        .toList(growable: false);

    return ProfileCardContent(
      primaryPhoto: photos.firstOrNull == null
          ? null
          : (url: photos.first.url, prompt: photos.first.prompt),
      additionalPhotos: additionalPhotos,
      attributes: attributes,
      lifestyle: lifestyle,
      relationshipGoal: profile.relationshipGoal,
      profilePrompts: normalizeProfilePromptAnswers(profile.profilePrompts),
      insights: ProfileCardInsights.fromProfile(
        profile,
        viewerProfile: viewerProfile,
        sharedRunTitle: sharedRunTitle,
      ),
    );
  }

  final ProfileCardPhoto? primaryPhoto;
  final List<ProfileCardPhoto> additionalPhotos;
  final List<ProfileCardFact> attributes;
  final List<ProfileCardFact> lifestyle;
  final RelationshipGoal? relationshipGoal;
  final List<ProfilePromptAnswer> profilePrompts;
  final ProfileCardInsights insights;
}

String? _trimToNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}
