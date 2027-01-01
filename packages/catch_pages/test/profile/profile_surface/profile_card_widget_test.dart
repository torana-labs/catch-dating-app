import 'package:catch_pages/profile/profile_surface/profile_body.dart';
import 'package:catch_pages/profile/profile_surface/profile_surface.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _profileCardHarness({required ThemeData theme}) {
  final profile = buildPublicProfile(
    name: 'Manan',
    age: 26,
  ).copyWith(city: 'in-mp-indore', relationshipGoal: RelationshipGoal.casual);

  return ProviderScope(
    child: MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 340,
            height: 820,
            child: ProfileSurface(profile: profile),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'ProfileSurface renders polished missing-photo state in light mode',
    (tester) async {
      await tester.pumpWidget(_profileCardHarness(theme: AppTheme.light));
      await tester.pump();

      expect(find.byType(CatchImageFallbackSurface), findsOneWidget);
      expect(
        find.text('A perfect event with me looks like...'),
        findsOneWidget,
      );
      // Running preferences are not part of the profile.
      expect(find.text('Running rhythm'), findsNothing);
      expect(find.text('5:00-7:00/km'), findsNothing);
      // The only detail on this profile was the relationship goal, which is
      // never shown, so the Details section is left out entirely.
      await tester.drag(
        find.byKey(ProfileBody.scrollViewKey),
        const Offset(0, -4000),
      );
      await tester.pump();
      expect(find.text('Details'), findsNothing);
      expect(find.text('Looking for'), findsNothing);
      // The relationship goal stays on the profile but is never shown.
      expect(find.text('Something casual'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ProfileSurface renders the same content in dark mode', (
    tester,
  ) async {
    await tester.pumpWidget(_profileCardHarness(theme: AppTheme.dark));
    await tester.pump();

    expect(find.byType(CatchImageFallbackSurface), findsOneWidget);
    expect(find.text('Manan, 26'), findsOneWidget);
    expect(find.text('A perfect event with me looks like...'), findsOneWidget);
    expect(find.text('Running rhythm'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProfileSurface resolves canonical city ids', (tester) async {
    final profile = buildPublicProfile(
      name: 'Suvrat',
      age: 26,
    ).copyWith(city: 'in-dl-delhi-ncr', occupation: 'Product designer');

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 844,
              child: ProfileSurface(profile: profile),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Product designer · Delhi NCR'), findsOneWidget);
    expect(find.text('IN-DL-DELHI-NCR'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProfileSurface tolerates text scale 1.5 in light and dark', (
    tester,
  ) async {
    final profile = buildPublicProfile(name: 'Manan', age: 26).copyWith(
      city: 'in-mp-indore',
      relationshipGoal: RelationshipGoal.relationship,
      height: 178,
      occupation: 'Product designer',
      company: 'Catch',
      education: EducationLevel.masters,
      drinking: DrinkingHabit.socially,
      workout: WorkoutFrequency.often,
    );

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: Scaffold(
              body: SizedBox(
                width: 390,
                height: 844,
                child: ProfileSurface(profile: profile),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Manan, 26'), findsOneWidget);
      expect(find.byType(CatchImageFallbackSurface), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('ProfileSurface omits prompt cards when prompts are blank', (
    tester,
  ) async {
    final profile = buildPublicProfile(name: 'Manan', age: 26).copyWith(
      profilePrompts: const [],
      city: 'in-mp-indore',
      relationshipGoal: RelationshipGoal.casual,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SizedBox(
              width: 340,
              height: 620,
              child: ProfileSurface(profile: profile),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('A perfect event with me looks like...'), findsNothing);
    expect(find.text('Manan, 26'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ProfileSurface handles long public profile text without overflow',
    (tester) async {
      final profile =
          buildPublicProfile(
            name: 'A very long display name that should not break the hero',
            age: 26,
            profilePrompts: normalizeProfilePromptAnswers([
              profilePromptAnswerFor(
                definition: profilePromptDefinition(
                  profilePromptPerfectEventId,
                ),
                answer:
                    'Long easy events, coffee after the finish, and a playlist that keeps the whole group moving without making the card feel cramped.',
              ),
            ]),
          ).copyWith(
            city: 'in-mp-indore',
            height: 180,
            occupation: 'Senior product designer with an unusually long title',
            company: 'A company with an unusually long name',
          );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SizedBox(
                width: 340,
                height: 620,
                child: ProfileSurface(profile: profile),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text('A perfect event with me looks like...'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Details'),
        300,
        scrollable: find
            .descendant(
              of: find.byKey(ProfileBody.scrollViewKey),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump();
      expect(find.text('Details'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProfileSurface renders compatibility reasons without running tags',
    (tester) async {
      final viewer = buildUser().copyWith(
        relationshipGoal: RelationshipGoal.relationship,
        languages: const [Language.english],
      );
      final profile = buildPublicProfile(name: 'Manan', age: 26).copyWith(
        relationshipGoal: RelationshipGoal.relationship,
        languages: const [Language.english],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SizedBox(
                width: 340,
                height: 740,
                child: ProfileSurface(
                  profile: profile,
                  viewerProfile: viewer,
                  sharedRunTitle: 'Thursday Morning Event',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('What you have in common'), findsOneWidget);
      expect(
        find.textContaining(
          RegExp('Thursday Morning Event', caseSensitive: false),
        ),
        findsOneWidget,
      );
      expect(find.text('You both speak English'), findsOneWidget);
      // Running preferences are not part of the profile: no run tags.
      expect(find.text('Social miles'), findsNothing);
      expect(find.text('Running rhythm'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
