import 'package:catch_pages/profile/profile_surface/profile_body.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_test_support/goldens/golden_pump.dart';
import 'package:catch_test_support/ui_captures/fixtures/sales_demo_synthetic_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The flagship Profile, golden-iterated in isolation, with every section type
/// part of the visual contract. The hero photo is a bundled fixture asset (offline-deterministic) warmed via `precache`.
/// Profile identity/copy comes from the checked sales demo persona projection so
/// captures, seed data, and this flagship golden share the same persona source.
/// Regenerate: flutter test --update-goldens apps/consumer/test/goldens/profile_view_test.dart
const _heroImageUrl = 'assets/fixtures/profile_portrait.jpg';
const _heroImage = AssetImage(_heroImageUrl);
final _persona = salesDemoSyntheticFixtures.publicProfile('nyc_maya_shah_001');

void main() {
  testWidgets('profile redesign (light + dark)', (tester) async {
    await matchCatchGolden(
      tester,
      'profile_redesign',
      size: const Size(440, 1820),
      precache: const <ImageProvider<Object>>[_heroImage],
      builder: (context) =>
          ProfileBody(data: _profileViewFromPersona(_persona)),
    );
  }, tags: const ['golden']);

  testWidgets('profile redesign dense long content (light + dark)', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'profile_redesign_dense_long_content',
      size: const Size(440, 2440),
      textScale: 1.1,
      precache: const <ImageProvider<Object>>[_heroImage],
      builder: (context) => ProfileBody(data: _denseLongProfileView()),
    );
  }, tags: const ['golden']);

  testWidgets('profile redesign missing photos dynamic type (light + dark)', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'profile_redesign_missing_photos_dynamic_type',
      size: const Size(390, 1960),
      textScale: 1.3,
      builder: (context) => ProfileBody(data: _missingPhotoProfileView()),
    );
  }, tags: const ['golden']);
}

ProfileView _profileViewFromPersona(PublicProfile profile) {
  final photoCaption = profile.effectiveProfilePhotos
      .skip(1)
      .firstOrNull
      ?.prompt
      ?.displayPrompt;
  return ProfileView(
    name: profile.name,
    age: profile.age,
    heroPhotoUrl: _heroImageUrl,
    kicker: 'Was at · sales demo roster',
    metaLine: [
      profile.occupation,
      profile.company,
      profile.city,
    ].nonNulls.join(' · '),
    sections: <ProfileSectionData>[
      const ProfileCompatibilitySectionData(
        title: 'Why you might click',
        reasons: <String>[
          'Shared event context from the sales demo roster',
          'Structured prompts and approved profile photos',
          'Projection-backed profile details',
        ],
        confidence: <String>['Verified photos', 'Active this week'],
      ),
      for (final prompt in profile.profilePrompts.take(2))
        ProfilePromptSectionData(
          question: prompt.displayPrompt,
          answer: prompt.answer,
        ),
      ProfilePhotoSectionData(imageUrl: _heroImageUrl, caption: photoCaption),
      ProfileFactsSectionData(
        title: 'Details',
        facts: [
          if (profile.occupation case final occupation?)
            (label: 'Job title', value: occupation),
          if (profile.height case final height?)
            (label: 'Height', value: '$height cm'),
          if (profile.company case final company?)
            (label: 'Company', value: company),
        ],
      ),
    ],
  );
}

ProfileView _denseLongProfileView() {
  return const ProfileView(
    name: 'Ananya Rajagopalan-Merchant',
    age: 31,
    heroPhotoUrl: _heroImageUrl,
    kicker: 'Was at · all-city social half shakeout',
    metaLine:
        'Urban planner · Lower Parel · 4 mutual clubs · Usually dawn miles',
    sections: <ProfileSectionData>[
      ProfileCompatibilitySectionData(
        title: 'Why you might click',
        reasons: <String>[
          'You both keep easy runs social and save harder efforts for planned workout days.',
          'Both profiles mention coffee, route planning, and low-pressure introductions after events.',
          'Recent attendance overlaps across community runs without exposing private location history.',
        ],
        confidence: <String>[
          'Verified photos',
          'Active this week',
          'Shared event',
          'Mutual club',
          'Prompt-rich',
          'Runner since 2021',
        ],
      ),
      const ProfilePromptSectionData(
        question: 'My perfect event looks like',
        answer:
            'A route with one quiet stretch, one place where the whole pack regroups, and enough time after for unhurried coffee.',
      ),
      const ProfilePromptSectionData(
        question: 'After an event, I am usually',
        answer:
            'Trying to remember everyone I spoke to, sending the route to friends, and pretending I did not plan the bakery stop.',
      ),
      const ProfilePromptSectionData(
        question: 'My green flag is',
        answer:
            'Someone who can keep a conversation alive at recovery pace and still notice when the group needs to slow down.',
      ),
      const ProfilePhotoSectionData(
        imageUrl: _heroImageUrl,
        caption:
            'The one hill on the route that everyone complains about and secretly wants to repeat.',
      ),
      const ProfilePhotoSectionData(
        imageUrl: _heroImageUrl,
        caption:
            'Post-run table evidence: medals, two extra coffees, and a route map covered in notes.',
      ),
      const ProfileFactsSectionData(
        title: 'Details',
        facts: const [
          (
            label: 'Job title',
            value: 'Urban planner focused on walkable neighborhoods',
          ),
          (
            label: 'Company',
            value: 'Designs safer street pilots with community groups',
          ),
          (label: 'Height', value: '168 cm'),
          (label: 'Education', value: 'Masters in urban design'),
        ],
      ),
    ],
  );
}

ProfileView _missingPhotoProfileView() {
  return const ProfileView(
    name: 'Maya Shah',
    age: 29,
    kicker: 'Was at · neighborhood 5K',
    metaLine: 'Product lead · Bandra · Prefers morning runs',
    sections: <ProfileSectionData>[
      ProfileCompatibilitySectionData(
        title: 'Why you might click',
        reasons: <String>[
          'Both of you use events for relaxed, in-person introductions.',
          'Profiles are compatible on pace, distance, and weekend timing.',
        ],
        confidence: <String>['Shared event', 'Current run preferences'],
      ),
      ProfilePromptSectionData(
        question: 'My perfect event looks like',
        answer:
            'A friendly 5K where people wait at turns and nobody treats the first kilometer like a race.',
      ),
      ProfilePhotoSectionData(
        imageUrl: null,
        caption:
            'Photo caption remains readable when the image fallback shows.',
      ),
      const ProfileFactsSectionData(
        title: 'Details',
        facts: const [
          (label: 'Job title', value: 'Product lead'),
          (label: 'Height', value: '162 cm'),
        ],
      ),
    ],
  );
}
