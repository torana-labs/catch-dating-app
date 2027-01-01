import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';

/// [profile] as the page shows it: what the two people share, prompts, photos,
/// details, then lifestyle. Running preferences are not part of the profile,
/// and the relationship goal stays on it but is never shown: no dating words
/// on any surface.
ProfileView profileViewFromPublicProfile(
  PublicProfile profile, {
  required AppLocalizations l10n,
  UserProfile? viewerProfile,
  String? sharedRunTitle,
}) {
  final event = sharedRunTitle?.trim() ?? '';
  final photos = profile.effectiveProfilePhotos;
  final metaLine = [
    ?_trimToNull(profile.occupation),
    ?_trimToNull(cityLabel(profile.city)),
  ].join(' · ');
  final insights = ProfileCardInsights.fromProfile(
    profile,
    viewerProfile: viewerProfile,
    sharedRunTitle: sharedRunTitle,
  );
  // The kicker over the name already says which event they were both at, so
  // the signals and reasons leave it out.
  final eventNamed = event.isNotEmpty;
  final confidence = [
    for (final signal in insights.confidenceSignals)
      if (!eventNamed || signal.kind != ProfileConfidenceSignalKind.sharedRun)
        signal.label,
  ];
  final reasons = [
    for (final reason in insights.compatibilityReasons)
      if (switch (reason.kind) {
        // Easy openers are a signal, not something in common.
        CompatibilityReasonKind.relationshipGoal ||
        CompatibilityReasonKind.easyOpener => false,
        CompatibilityReasonKind.sharedRun => !eventNamed,
        CompatibilityReasonKind.language => true,
      })
        reason.label,
  ];
  final details = _facts({
    l10n.userProfileSelfProfileEditTabStateLabelHeight:
        switch (profile.height) {
          final height? => l10n.swipesProfileCardContentTextHeightCm(
            height: height,
          ),
          null => null,
        },
    // The job stands under the name; a company never shows without one.
    l10n.userProfileSelfProfileEditTabStateLabelCompany:
        _trimToNull(profile.occupation) == null ? null : profile.company,
    l10n.userProfileSelfProfileEditTabStateLabelEducation:
        profile.education?.label,
    l10n.userProfileSelfProfileEditTabStateLabelReligion:
        profile.religion?.label,
    l10n.userProfileSelfProfileEditTabStateLabelLanguages: profile.languages
        .map((language) => language.label)
        .join(', '),
  });
  final lifestyle = _facts({
    l10n.safetySettingsScreenTitleProfileAnswerDrinking:
        profile.drinking?.label,
    l10n.safetySettingsScreenTitleProfileAnswerSmoking: profile.smoking?.label,
    l10n.userProfileSelfProfileEditTabStateLabelWorkout: profile.workout?.label,
    l10n.userProfileSelfProfileEditTabStateLabelDiet: profile.diet?.label,
    l10n.safetySettingsScreenTitleProfileAnswerChildren:
        profile.children?.label,
  });

  return ProfileView(
    name: profile.name,
    age: profile.age,
    heroPhotoUrl: photos.firstOrNull?.url.trim(),
    kicker: eventNamed ? l10n.profileWasAtEvent(eventTitle: event) : null,
    metaLine: _trimToNull(metaLine),
    sections: [
      if (confidence.isNotEmpty || reasons.isNotEmpty)
        ProfileCompatibilitySectionData(
          title: reasons.isEmpty
              ? l10n.swipesProfileViewMapperTitleProfileSignals
              : l10n.swipesProfileViewMapperTitleInCommon,
          reasons: reasons,
          confidence: confidence,
        ),
      for (final prompt in normalizeProfilePromptAnswers(
        profile.profilePrompts,
      ))
        ProfilePromptSectionData(
          question: prompt.displayPrompt,
          answer: prompt.answer,
        ),
      for (final photo in photos.skip(1))
        ProfilePhotoSectionData(
          imageUrl: photo.url.trim(),
          caption: photo.prompt?.displayPrompt,
        ),
      if (details.isNotEmpty)
        ProfileFactsSectionData(
          title: l10n.swipesProfileViewMapperTitleDetails,
          facts: details,
        ),
      if (lifestyle.isNotEmpty)
        ProfileFactsSectionData(
          title: l10n.swipesProfileViewMapperTitleLifestyle,
          facts: lifestyle,
        ),
    ],
  );
}

/// What was answered, in order.
List<ProfileFact> _facts(Map<String, String?> answers) => [
  for (final MapEntry(key: label, :value) in answers.entries)
    if (_trimToNull(value) case final value?) (label: label, value: value),
];

String? _trimToNull(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}
