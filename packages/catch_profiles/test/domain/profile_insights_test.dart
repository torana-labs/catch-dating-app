import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

ActivityPreferences runningPrefs({
  int paceMinSecsPerKm = defaultPaceMinSecsPerKm,
  int paceMaxSecsPerKm = defaultPaceMaxSecsPerKm,
  List<PreferredDistance> preferredDistances = const [],
  List<RunReason> runningReasons = const [],
  List<PreferredRunTime> preferredRunTimes = const [],
}) {
  return ActivityPreferences(
    running: RunningPreferences(
      paceMinSecsPerKm: paceMinSecsPerKm,
      paceMaxSecsPerKm: paceMaxSecsPerKm,
      preferredDistances: preferredDistances,
      runningReasons: runningReasons,
      preferredRunTimes: preferredRunTimes,
      version: currentRunPreferencesVersion,
    ),
  );
}

void main() {
  group('profileQualitySummary', () {
    test('scores strong public profiles and omits suggestions', () {
      final base = buildPublicProfile(
        photoUrls: const ['1.jpg', '2.jpg', '3.jpg'],
        profilePrompts: [
          for (final promptId in defaultProfilePromptIds)
            profilePromptAnswerFor(
              definition: profilePromptDefinition(promptId),
              answer: 'A specific answer for $promptId.',
            ),
        ],
      );
      final profile = base.copyWith(
        profilePhotos: [
          base.profilePhotos[0].copyWith(
            prompt: const PhotoPromptAnswer(
              photoIndex: 0,
              promptId: 'proofIRun',
              prompt: 'Proof I actually event',
              caption: 'Morning miles.',
            ),
          ),
          base.profilePhotos[1].copyWith(
            prompt: const PhotoPromptAnswer(
              photoIndex: 1,
              promptId: 'finishLine',
              prompt: 'After the finish line',
              caption: 'Coffee stop.',
            ),
          ),
          base.profilePhotos[2],
        ],
        occupation: 'Designer',
        workout: WorkoutFrequency.often,
      );

      final summary = profileQualitySummary(profile);

      expect(summary.score, 100);
      expect(summary.isStrong, isTrue);
      expect(summary.suggestions, isEmpty);
    });

    test('returns the highest impact missing suggestions first', () {
      final summary = profileQualitySummary(buildPublicProfile());

      expect(summary.score, lessThan(85));
      expect(summary.suggestions.map((suggestion) => suggestion.kind), [
        ProfileQualitySuggestionKind.photos,
        ProfileQualitySuggestionKind.profilePrompts,
        ProfileQualitySuggestionKind.photoPrompts,
      ]);
    });

    test('leaves running preferences out of the score', () {
      final profile = buildPublicProfile();
      final withRunning = profile.copyWith(
        activityPreferences: runningPrefs(
          preferredDistances: const [PreferredDistance.fiveK],
          runningReasons: const [RunReason.community],
          preferredRunTimes: const [PreferredRunTime.morning],
        ),
      );

      expect(
        profileQualitySummary(withRunning).score,
        profileQualitySummary(profile).score,
      );
    });

    test('leaves what someone is looking for out of the score', () {
      final profile = buildPublicProfile();
      final without = profileQualitySummary(profile);
      final withGoal = profileQualitySummary(
        profile.copyWith(relationshipGoal: RelationshipGoal.relationship),
      );

      expect(without.totalItems, 5);
      expect(withGoal.score, without.score);
      expect([
        for (final suggestion in [
          ...without.suggestions,
          ...profileQualitySummary(
            buildPublicProfile(photoUrls: const ['1.jpg', '2.jpg', '3.jpg']),
          ).suggestions,
        ])
          suggestion.kind,
      ], isNot(contains(ProfileQualitySuggestionKind.relationshipGoal)));
    });
  });

  group('compatibilityReasonsForProfile', () {
    test('ranks shared event and concrete overlaps', () {
      final viewer = buildUser().copyWith(
        relationshipGoal: RelationshipGoal.relationship,
        activityPreferences: runningPrefs(
          preferredDistances: const [PreferredDistance.fiveK],
          runningReasons: const [RunReason.community],
          preferredRunTimes: const [PreferredRunTime.morning],
        ),
        languages: const [Language.english, Language.hindi],
      );
      final target = buildPublicProfile().copyWith(
        relationshipGoal: RelationshipGoal.relationship,
        activityPreferences: runningPrefs(
          preferredDistances: const [PreferredDistance.fiveK],
          runningReasons: const [RunReason.community],
          preferredRunTimes: const [PreferredRunTime.earlyMorning],
        ),
        languages: const [Language.english],
      );

      final reasons = compatibilityReasonsForProfile(
        targetProfile: target,
        viewerProfile: viewer,
        sharedRunTitle: 'Thursday Morning Event',
      );

      expect(reasons.map((reason) => reason.label), [
        'You met at Thursday Morning Event',
        'You are both looking for long-term relationship',
        'You both speak English',
      ]);
    });

    test('never gives shared running preferences as a reason', () {
      final viewer = buildUser().copyWith(
        activityPreferences: runningPrefs(
          preferredDistances: const [PreferredDistance.fiveK],
          runningReasons: const [RunReason.social],
          preferredRunTimes: const [PreferredRunTime.morning],
        ),
      );
      final target = buildPublicProfile().copyWith(
        activityPreferences: runningPrefs(
          preferredDistances: const [PreferredDistance.fiveK],
          runningReasons: const [RunReason.social],
          preferredRunTimes: const [PreferredRunTime.earlyMorning],
        ),
      );

      final reasons = compatibilityReasonsForProfile(
        targetProfile: target,
        viewerProfile: viewer,
      );

      expect(
        reasons.map((reason) => reason.label),
        everyElement(isNot(anyOf(contains(' run'), contains('pace')))),
      );
    });
  });
}
