import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_pages/profile/profile_surface/profile_view_mapper.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  test('a profile reads in one order, trimmed, with every fact named', () {
    final base = buildPublicProfile(
      photoUrls: const [
        'https://img.example/1.jpg',
        'https://img.example/2.jpg',
        'https://img.example/3.jpg',
      ],
    );
    final profile = base.copyWith(
      city: 'in-mp-indore',
      relationshipGoal: RelationshipGoal.casual,
      profilePrompts: normalizeProfilePromptAnswers([
        profilePromptAnswerFor(
          definition: profilePromptDefinition(profilePromptPerfectEventId),
          answer: '  Long events and filter coffee.  ',
        ),
      ]),
      profilePhotos: [
        base.profilePhotos[0],
        base.profilePhotos[1].copyWith(
          prompt: const PhotoPromptAnswer(
            photoIndex: 1,
            promptId: 'finishLine',
            prompt: 'After the finish line',
          ),
        ),
        base.profilePhotos[2],
      ],
      height: 170,
      occupation: '  Designer  ',
      company: '  Catch  ',
      education: EducationLevel.masters,
      religion: Religion.hindu,
      languages: const [Language.english, Language.hindi],
      drinking: DrinkingHabit.socially,
      smoking: SmokingHabit.never,
      workout: WorkoutFrequency.often,
      diet: DietaryPreference.vegetarian,
      children: ChildrenStatus.wantSomeday,
    );

    final view = profileViewFromPublicProfile(profile, l10n: _l10n);

    expect(view.heroPhotoUrl, 'https://img.example/1.jpg');
    expect(view.metaLine, 'Designer · Indore');
    expect(view.sections, [
      isA<ProfilePromptSectionData>(),
      isA<ProfilePhotoSectionData>(),
      isA<ProfilePhotoSectionData>(),
      isA<ProfileFactsSectionData>(),
      isA<ProfileFactsSectionData>(),
    ]);
    final prompt = view.sections[0] as ProfilePromptSectionData;
    final second = view.sections[1] as ProfilePhotoSectionData;
    final third = view.sections[2] as ProfilePhotoSectionData;
    final details = view.sections[3] as ProfileFactsSectionData;
    final lifestyle = view.sections[4] as ProfileFactsSectionData;
    expect(prompt.answer, 'Long events and filter coffee.');
    expect(second.caption, 'After the finish line');
    expect(third.imageUrl, 'https://img.example/3.jpg');
    // The relationship goal is never shown, and the city is under the name.
    expect(details.facts, [
      (label: 'Height', value: '170 cm'),
      (label: 'Job title', value: 'Designer'),
      (label: 'Company', value: 'Catch'),
      (label: 'Education', value: "Master's"),
      (label: 'Religion', value: 'Hindu'),
      (label: 'Languages', value: 'English, Hindi'),
    ]);
    expect(lifestyle.facts, [
      (label: 'Drinking', value: 'Socially'),
      (label: 'Smoking', value: 'Never'),
      (label: 'Workout', value: 'Often'),
      (label: 'Diet', value: 'Vegetarian'),
      (label: 'Children', value: 'Want someday'),
    ]);
  });

  test('the event both were at is said once, and a shared goal never', () {
    final viewer = buildUser().copyWith(
      relationshipGoal: RelationshipGoal.friendship,
      languages: const [Language.english],
    );
    final profile = buildPublicProfile().copyWith(
      relationshipGoal: RelationshipGoal.friendship,
      languages: const [Language.english],
    );

    final view = profileViewFromPublicProfile(
      profile,
      l10n: _l10n,
      viewerProfile: viewer,
      sharedRunTitle: 'Friday Evening Event',
    );

    expect(view.kicker, contains('Friday Evening Event'));
    final common = view.sections.first as ProfileCompatibilitySectionData;
    expect(common.title, 'What you have in common');
    expect(common.reasons, ['You both speak English']);
    expect(
      common.confidence.where((signal) => signal.contains('Friday')),
      isEmpty,
    );
  });

  test('blank answers leave nothing behind', () {
    final view = profileViewFromPublicProfile(
      buildPublicProfile().copyWith(
        profilePrompts: const [],
        occupation: '   ',
        company: '   ',
      ),
      l10n: _l10n,
    );
    expect(view.sections.whereType<ProfilePromptSectionData>(), isEmpty);
    expect(view.sections.whereType<ProfileFactsSectionData>(), isEmpty);
  });
}
