import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/pages/event/event_book_sheet.dart';
import 'package:catch_dating_app/pages/event/event_run_questions_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/profile_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Result {
  bool? value;
}

Future<_Result> _openSheet(
  WidgetTester tester, {
  String? price,
  String? placesNote,
  String? phoneNumber,
  UserProfile? runQuestionsFor,
  bool questionsOnly = false,
  FakeProfileRepository? profiles,
}) async {
  final result = _Result();
  final event = buildEvent(name: 'Sunrise social run');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userProfileRepositoryProvider.overrideWithValue(
          profiles ?? FakeProfileRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Center(
            child: CatchButton(
              label: 'Book',
              onPressed: () async => result.value = questionsOnly
                  ? await showEventRunQuestionsSheet(
                      context,
                      event: event,
                      userProfile: runQuestionsFor!,
                    )
                  : await showEventBookSheet(
                      context,
                      event: event,
                      price: price,
                      placesNote: placesNote,
                      phoneNumber: phoneNumber,
                      runQuestionsFor: runQuestionsFor,
                    ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Book'));
  await pumpFeatureUi(tester);
  return result;
}

Future<void> _tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await pumpFeatureUi(tester);
  await tester.tap(finder);
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('a free place books without a price', (tester) async {
    final result = await _openSheet(tester);

    expect(find.text('Book Sunrise social run'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Your number'), findsNothing);
    expect(find.text('Two quick questions'), findsNothing);

    await tester.tap(find.byKey(EventBookSheetKeys.confirm));
    await pumpFeatureUi(tester);
    expect(find.text('Book Sunrise social run'), findsNothing);
    expect(result.value, isTrue);
  });

  testWidgets('a paid place shows its price, places and the guest number', (
    tester,
  ) async {
    await _openSheet(
      tester,
      price: '₹499',
      placesNote: '2 places left',
      phoneNumber: '+91 98200 00000',
    );

    expect(find.text('Pay ₹499'), findsOneWidget);
    expect(find.text('2 places left'), findsOneWidget);
    expect(find.text('+91 98200 00000'), findsOneWidget);
  });

  testWidgets('closing the sheet does not book', (tester) async {
    final result = await _openSheet(tester);
    Navigator.of(tester.element(find.text('Book Sunrise social run'))).pop();
    await pumpFeatureUi(tester);

    expect(result.value, isFalse);
  });

  group('a run that needs the guest pace', () {
    final guest = buildUser(runPreferencesVersion: 0);

    testWidgets('saves the answers to the profile, then shows the place', (
      tester,
    ) async {
      final profiles = FakeProfileRepository();
      await _openSheet(tester, runQuestionsFor: guest, profiles: profiles);

      expect(find.text('Two quick questions'), findsOneWidget);
      expect(find.text('Book Sunrise social run'), findsNothing);

      await _tapAndSettle(
        tester,
        find.byKey(EventBookSheetKeys.pace(EventRunPace.brisk)),
      );
      await tester.ensureVisible(find.byKey(EventBookSheetKeys.distances));
      await pumpFeatureUi(tester);
      final tenK = find.descendant(
        of: find.byKey(EventBookSheetKeys.distances),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CatchChip &&
              widget.mode != null &&
              widget.label == PreferredDistance.tenK.label,
        ),
      );
      tester.widget<CatchChip>(tenK).onPressed!();
      await pumpFeatureUi(tester);
      await _tapAndSettle(tester, find.byKey(EventBookSheetKeys.runContinue));

      final fields = profiles.updatedPatches.single.toFieldsJson();
      final running = ActivityPreferences.fromJson(
        fields['activityPreferences']! as Map<String, Object?>,
      ).running;
      expect(running.paceMinSecsPerKm, EventRunPace.brisk.minSecsPerKm);
      expect(running.paceMaxSecsPerKm, EventRunPace.brisk.maxSecsPerKm);
      expect(running.preferredDistances, contains(PreferredDistance.tenK));
      expect(running.version, currentRunPreferencesVersion);
      expect(find.text('Book Sunrise social run'), findsOneWidget);
    });

    testWidgets('a failed save stays on the questions with an error', (
      tester,
    ) async {
      final profiles = FakeProfileRepository()
        ..updateError = Exception('offline');
      final result = await _openSheet(
        tester,
        runQuestionsFor: guest,
        profiles: profiles,
      );

      await _tapAndSettle(
        tester,
        find.byKey(EventBookSheetKeys.pace(EventRunPace.steady)),
      );
      await _tapAndSettle(tester, find.byKey(EventBookSheetKeys.runContinue));

      expect(profiles.updatedPatches, hasLength(1));
      expect(find.text('Two quick questions'), findsOneWidget);
      expect(find.text('Book Sunrise social run'), findsNothing);
      expect(find.byKey(EventBookSheetKeys.confirm), findsNothing);
      expect(result.value, isNull);
    });

    testWidgets('before a waitlist it asks only the questions', (tester) async {
      final profiles = FakeProfileRepository();
      final result = await _openSheet(
        tester,
        runQuestionsFor: guest,
        questionsOnly: true,
        profiles: profiles,
      );

      expect(find.text('Continue'), findsOneWidget);
      await _tapAndSettle(
        tester,
        find.byKey(EventBookSheetKeys.pace(EventRunPace.chatty)),
      );
      await _tapAndSettle(tester, find.byKey(EventBookSheetKeys.runContinue));

      expect(profiles.updatedPatches, hasLength(1));
      expect(find.text('Two quick questions'), findsNothing);
      expect(result.value, isTrue);
    });
  });
}
