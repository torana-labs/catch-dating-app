import 'package:catch_consumer_app/profile/widgets/inline_editor_save.dart';
import 'package:catch_consumer_app/profile/widgets/profile_answer_visibility_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<UpdateUserProfilePatch>> pumpSection(
    WidgetTester tester,
    UserProfile user, {
    Object? failWith,
  }) async {
    final saved = <UpdateUserProfilePatch>[];
    Future<void> save(UpdateUserProfilePatch patch) async {
      saved.add(patch);
      if (failWith != null) throw failWith;
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProfileAnswerVisibilitySection(
              user: user,
              saver: ProfileFieldSaver(
                saveFields: save,
                saveFieldsFromLatest: (buildPatch) async {},
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return saved;
  }

  bool shown(WidgetTester tester, String id) => tester
      .widget<CatchToggleInput>(
        find.descendant(
          of: find.byKey(ValueKey('profile-answer-visibility-$id')),
          matching: find.byType(CatchToggleInput),
        ),
      )
      .value;

  testWidgets('shows each answer unless its hide switch is set', (
    tester,
  ) async {
    await pumpSection(tester, buildUser());

    expect(find.text('PROFILE ANSWERS GUESTS SEE'), findsOneWidget);
    // Religion stays hidden until the guest turns it on.
    expect(shown(tester, 'religion'), isFalse);
    expect(shown(tester, 'drinking'), isTrue);
    expect(shown(tester, 'children'), isTrue);
  });

  testWidgets('turning an answer off saves its hide field', (tester) async {
    final saved = await pumpSection(tester, buildUser());

    await tester.tap(
      find.byKey(const ValueKey('profile-answer-visibility-drinking')),
    );
    await pumpFeatureUi(tester);

    expect(saved.single.toFieldsJson(), {'prefsHideDrinking': true});
  });

  testWidgets('a failed save says so beside the switches', (tester) async {
    await pumpSection(tester, buildUser(), failWith: StateError('offline'));

    await tester.tap(
      find.byKey(const ValueKey('profile-answer-visibility-smoking')),
    );
    await pumpFeatureUi(tester);

    expect(find.byType(CatchBanner), findsOneWidget);
  });
}
