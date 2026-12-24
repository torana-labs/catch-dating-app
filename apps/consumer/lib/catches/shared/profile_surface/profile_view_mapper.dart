import 'package:catch_connections/domain/swipe.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_card_content.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_view.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';

/// Maps [ProfileCardContent] (which already projects a `PublicProfile` into
/// display content + insights) onto the section-based [ProfileView] the flagship
/// renders. Section order mirrors the handoff profile template:
/// compatibility, prompts, photos, details, then lifestyle. Running
/// preferences are not part of the profile, so they never show here.
ProfileView profileViewFromCardContent(
  ProfileCardContent content, {
  required AppLocalizations l10n,
  required String name,
  required int age,
  String? kicker,
  ActivityKind? kickerActivity,
  String? metaLine,
}) {
  final sections = <ProfileSectionData>[];

  // 1 · What the two people share. The kicker over the name already says which
  // event they were both at, so the signals and reasons leave it out.
  final eventNamed = kicker != null;
  final confidence = content.insights.confidenceSignals
      .where(
        (signal) =>
            !eventNamed || signal.kind != ProfileConfidenceSignalKind.sharedRun,
      )
      .map((signal) => signal.label)
      .toList();
  // A shared relationship goal is never shown: no dating words on any
  // surface. Easy openers are a signal, not something in common.
  final reasons = content.insights.compatibilityReasons
      .where(
        (reason) => switch (reason.kind) {
          CompatibilityReasonKind.relationshipGoal ||
          CompatibilityReasonKind.easyOpener => false,
          CompatibilityReasonKind.sharedRun => !eventNamed,
          CompatibilityReasonKind.language => true,
        },
      )
      .map((reason) => reason.label)
      .toList();
  if (confidence.isNotEmpty || reasons.isNotEmpty) {
    final title = reasons.isEmpty
        ? l10n.swipesProfileViewMapperTitleProfileSignals
        : l10n.swipesProfileViewMapperTitleInCommon;
    sections.add(
      ProfileCompatibilitySectionData(
        title: title,
        reasons: reasons,
        confidence: confidence,
        reaction: _target(
          l10n.swipesProfileViewMapperVisiblecopyCompatibility,
          SwipeReactionTargetType.compatibility,
          title,
          [...confidence, ...reasons].join(' · '),
        ),
      ),
    );
  }

  // 2 · Prompts.
  for (final prompt in content.profilePrompts) {
    sections.add(
      ProfilePromptSectionData(
        question: prompt.displayPrompt,
        answer: prompt.answer,
        reaction: _target(
          l10n.swipesProfileViewMapperVisiblecopyProfilePromptPromptid(
            promptId: prompt.promptId,
          ),
          SwipeReactionTargetType.profilePrompt,
          prompt.displayPrompt,
          prompt.answer,
        ),
      ),
    );
  }

  final additional = content.additionalPhotos;

  // 3 · Inset photos.
  for (final (index, photo) in additional.indexed) {
    sections.add(_photoSection(name, photo, ordinal: index + 2));
  }

  // 4 · Details.
  final detailsFacts = _detailsFacts(content);
  if (detailsFacts.isNotEmpty) {
    sections.add(
      ProfileFactsSectionData(
        title: l10n.swipesProfileViewMapperTitleDetails,
        facts: detailsFacts,
        reaction: _target(
          l10n.swipesProfileViewMapperVisiblecopyDetails,
          SwipeReactionTargetType.details,
          l10n.swipesProfileViewMapperVisiblecopyDetails4d7b56,
          detailsFacts.map((fact) => fact.text).join(' · '),
        ),
      ),
    );
  }

  // 5 · Lifestyle.
  if (content.lifestyle.isNotEmpty) {
    sections.add(
      ProfileFactsSectionData(
        title: l10n.swipesProfileViewMapperTitleLifestyle,
        facts: content.lifestyle
            .map((fact) => ProfileFact(icon: fact.icon, text: fact.text))
            .toList(),
        reaction: _target(
          l10n.swipesProfileViewMapperVisiblecopyLifestyle,
          SwipeReactionTargetType.lifestyle,
          l10n.swipesProfileViewMapperVisiblecopyLifestyle900024,
          content.lifestyle.map((fact) => fact.text).join(' · '),
        ),
      ),
    );
  }

  final hero = content.primaryPhoto;
  return ProfileView(
    name: name,
    age: age,
    heroPhotoUrl: hero?.url.trim(),
    heroReaction: hero == null
        ? null
        : _target(
            l10n.swipesProfileViewMapperVisiblecopyHeroPhoto,
            SwipeReactionTargetType.heroPhoto,
            l10n.swipesProfileViewMapperVisiblecopyMainPhoto,
            _photoPreview(
              name,
              l10n.swipesProfileViewMapperVisiblecopyMainProfilePhoto,
              hero.prompt,
            ),
          ),
    kicker: kicker,
    kickerActivity: kickerActivity,
    metaLine: metaLine,
    sections: sections,
  );
}

List<ProfileFact> _detailsFacts(ProfileCardContent content) {
  return [
    // The relationship goal stays on the profile but is never shown: no
    // dating words on any surface.
    for (final fact in content.attributes)
      ProfileFact(icon: fact.icon, text: fact.text),
  ];
}

ProfilePhotoSectionData _photoSection(
  String name,
  ProfileCardPhoto photo, {
  required int ordinal,
}) {
  final ordinalLabel = ordinal == 2
      ? 'second profile photo'
      : 'profile photo $ordinal';
  return ProfilePhotoSectionData(
    imageUrl: photo.url.trim(),
    caption: photo.prompt?.displayPrompt,
    reaction: _target(
      'photo-$ordinal',
      SwipeReactionTargetType.photo,
      'Photo $ordinal',
      _photoPreview(name, ordinalLabel, photo.prompt),
    ),
  );
}

ProfileReactionTarget _target(
  String id,
  SwipeReactionTargetType type,
  String label,
  String preview,
) => ProfileReactionTarget(
  id: id,
  type: type,
  label: label,
  preview: _truncatePreview(preview),
);

String _photoPreview(
  String name,
  String ordinalLabel,
  PhotoPromptAnswer? prompt,
) {
  final photoPrompt = prompt?.displayPrompt.trim();
  if (photoPrompt != null && photoPrompt.isNotEmpty) return photoPrompt;
  return "$name's $ordinalLabel";
}

String _truncatePreview(String value) {
  const maxPreviewLength = 180;
  final trimmed = value.trim();
  if (trimmed.length <= maxPreviewLength) return trimmed;
  return '${trimmed.substring(0, maxPreviewLength - 1)}…';
}
