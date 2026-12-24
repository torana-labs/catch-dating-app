import 'package:catch_consumer_app/catches/shared/profile_surface/profile_card_content.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_view.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_view_mapper.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  group('profileViewFromCardContent', () {
    test('maps public profile content into the handoff body sequence', () {
      final content = ProfileCardContent(
        primaryPhoto: (
          url: 'https://img.example/main.jpg',
          prompt: const PhotoPromptAnswer(
            photoIndex: 0,
            promptId: 'startLine',
            prompt: 'At the start line',
          ),
        ),
        additionalPhotos: const [
          (
            url: 'https://img.example/two.jpg',
            prompt: PhotoPromptAnswer(
              photoIndex: 1,
              promptId: 'finishLine',
              prompt: 'After the finish line',
            ),
          ),
          (
            url: 'https://img.example/three.jpg',
            prompt: PhotoPromptAnswer(
              photoIndex: 2,
              promptId: 'coffee',
              prompt: 'Post-run table',
            ),
          ),
        ],
        attributes: [
          (icon: CatchIcons.work, text: 'Designer at Catch'),
          (icon: CatchIcons.measure, text: '170 cm'),
        ],
        lifestyle: [(icon: CatchIcons.sustainability, text: 'Vegetarian')],
        relationshipGoal: RelationshipGoal.casual,
        profilePrompts: const [
          ProfilePromptAnswer(
            promptId: 'perfectRun',
            prompt: 'A perfect event with me looks like...',
            answer: 'A relaxed 5K and coffee after.',
          ),
        ],
        insights: const ProfileCardInsights(
          quality: ProfileQualitySummary(
            score: 100,
            completedItems: 1,
            totalItems: 1,
            suggestions: [],
          ),
          confidenceSignals: [
            ProfileConfidenceSignal(
              kind: ProfileConfidenceSignalKind.completeProfile,
              label: 'Verified photos',
            ),
          ],
          compatibilityReasons: [
            CompatibilityReason(
              kind: CompatibilityReasonKind.sharedRun,
              label: 'You met at Thursday 5K',
            ),
          ],
        ),
      );

      final view = profileViewFromCardContent(
        content,
        l10n: _l10n,
        name: 'Maya',
        age: 29,
      );
      final common = view.sections[0] as ProfileCompatibilitySectionData;
      expect(common.title, 'What you have in common');
      expect(common.reasons, ['You met at Thursday 5K']);

      // With the event over the name, the section does not say it again.
      final named = profileViewFromCardContent(
        content,
        l10n: _l10n,
        name: 'Maya',
        age: 29,
        kicker: 'Was at · Thursday 5K',
      );
      final signals = named.sections[0] as ProfileCompatibilitySectionData;
      expect(signals.reasons, isEmpty);
      expect(signals.confidence, ['Verified photos']);

      expect(view.heroReaction?.label, 'Main photo');
      expect(view.sections[0], isA<ProfileCompatibilitySectionData>());
      expect(view.sections[1], isA<ProfilePromptSectionData>());
      // Running preferences are not part of the profile, so no running
      // section sits between the prompts and the photos.
      expect(view.sections[2], isA<ProfilePhotoSectionData>());
      expect(view.sections[3], isA<ProfilePhotoSectionData>());
      expect(view.sections[4], isA<ProfileFactsSectionData>());
      expect(view.sections[5], isA<ProfileFactsSectionData>());
      expect(view.sections, hasLength(6));

      final details = view.sections[4] as ProfileFactsSectionData;
      expect(details.title, 'Details');
      // The relationship goal stays on the profile but is never shown.
      expect(details.reaction?.preview, isNot(contains('Something casual')));
      expect(details.facts.map((fact) => fact.text), [
        'Designer at Catch',
        '170 cm',
      ]);

      final lifestyle = view.sections[5] as ProfileFactsSectionData;
      expect(lifestyle.title, 'Lifestyle');
      expect(lifestyle.facts.single.text, 'Vegetarian');
    });
  });
}
