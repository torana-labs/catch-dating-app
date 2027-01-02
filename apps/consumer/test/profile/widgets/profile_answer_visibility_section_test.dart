import 'dart:async';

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
    Completer<void>? saving,
  }) async {
    final saved = <UpdateUserProfilePatch>[];
    Future<void> save(UpdateUserProfilePatch patch) async {
      saved.add(patch);
      await saving?.future;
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
      .value!;

  testWidgets('shows each answer unless its hide switch is set', (
    tester,
  ) async {
    await pumpSection(tester, buildUser());

    expect(find.text('Profile answers guests see'), findsOneWidget);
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

  testWidgets('a switch shows its new value from the tap on', (tester) async {
    final user = buildUser();
    final saving = Completer<void>();
    final saved = await pumpSection(tester, user, saving: saving);
    final drinking = find.byKey(
      const ValueKey('profile-answer-visibility-drinking'),
    );

    await tester.tap(drinking);
    await tester.pump();
    expect(shown(tester, 'drinking'), isFalse);
    // One at a time.
    await tester.tap(
      find.byKey(const ValueKey('profile-answer-visibility-smoking')),
    );
    await tester.pump();
    expect(shown(tester, 'smoking'), isTrue);

    // Saved, and the profile with it is still on its way.
    saving.complete();
    await pumpFeatureUi(tester);
    expect(shown(tester, 'drinking'), isFalse);
    await pumpSection(tester, user.copyWith(prefsHideDrinking: true));
    expect(shown(tester, 'drinking'), isFalse);
    await pumpSection(tester, user);
    expect(shown(tester, 'drinking'), isTrue);
    expect(saved, hasLength(1));
  });

  testWidgets('a failed save stands over its switch, which goes back', (
    tester,
  ) async {
    await pumpSection(tester, buildUser(), failWith: StateError('offline'));

    await tester.tap(
      find.byKey(const ValueKey('profile-answer-visibility-smoking')),
    );
    await pumpFeatureUi(tester);

    expect(shown(tester, 'smoking'), isTrue);
    final notice = tester.getRect(find.byType(CatchNotice)).center.dy;
    double row(String id) => tester
        .getRect(find.byKey(ValueKey('profile-answer-visibility-$id')))
        .center
        .dy;
    expect(notice, greaterThan(row('drinking')));
    expect(notice, lessThan(row('smoking')));
  });
}
