import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_consumer_app/profile/profile_editor.dart';
import 'package:catch_consumer_app/profile/profile_screen.dart';
import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid.dart';
import 'package:catch_consumer_app/profile/shared/photo_upload_controller.dart';
import 'package:catch_consumer_app/profile/widgets/inline_editor_save.dart';
import 'package:catch_consumer_app/profile/widgets/profile_inline_choice_editor.dart';
import 'package:catch_consumer_app/profile/widgets/profile_inline_prompt_entry_editor.dart';
import 'package:catch_consumer_app/profile/widgets/profile_tab_body.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart'
    show CatchFieldTokens, CatchInsets;
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

part 'profile_choice_editors_tests.dart';
part 'profile_editing_prompts_tests.dart';
part 'profile_shell_layout_tests.dart';

Widget _profileTab(UserProfile user) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: CatchPane(
          key: const ValueKey('profile-tab-scroll-view'),
          child: ProfileEditor(
            user: user,
            uploadState: const PhotoUploadState(),
          ),
        ),
      ),
    ),
  );
}

/// Rows mounted alone in these tests never save.
const _unusedProfileSaver = ProfileFieldSaver(
  saveFields: _unusedSave,
  saveFieldsFromLatest: _unusedLatestSave,
);

Future<void> _unusedSave(UpdateUserProfilePatch patch) =>
    throw StateError('This test does not save.');

Future<void> _unusedLatestSave(
  UpdateUserProfilePatch Function(UserProfile latest) buildPatch,
) => throw StateError('This test does not save.');

Widget _profileWidgetHarness(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: child),
    ),
  );
}

Future<void> _pumpProfileTab(WidgetTester tester, UserProfile user) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 2200);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_profileTab(user));
  await tester.pump();
}

UserProfile _profilePreviewScrollFixture() {
  return buildUser(name: 'Suvrat Garg').copyWith(
    relationshipGoal: RelationshipGoal.relationship,
    height: 178,
    occupation: 'Product designer',
    company: 'Catch',
    education: EducationLevel.masters,
    religion: Religion.hindu,
    languages: const [Language.english, Language.hindi],
    drinking: DrinkingHabit.socially,
    smoking: SmokingHabit.never,
    workout: WorkoutFrequency.often,
    diet: DietaryPreference.vegetarian,
    children: ChildrenStatus.wantSomeday,
  );
}

Future<void> _pumpEditableProfileTab(
  WidgetTester tester,
  UserProfile user,
  FakeProfileEditUserProfileRepository repository,
) async {
  repository.latestProfile = user;
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 2200);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_editableProfileTab(user, repository));
  await tester.pump();
  await tester.pump();
}

Widget _editableProfileTab(
  UserProfile user,
  FakeProfileEditUserProfileRepository repository,
) {
  return ProviderScope(
    overrides: [
      // Test-only scoped overrides deliberately replace app-root providers.
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
      uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
      errorLoggerProvider.overrideWithValue(_SilentErrorLogger()),
      // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
      userProfileRepositoryProvider.overrideWithValue(repository),
    ],
    child: _ProfileEditProviderPrimer(
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CatchPane(
            key: const ValueKey('profile-tab-scroll-view'),
            child: ProfileEditor(
              user: user,
              uploadState: const PhotoUploadState(),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _dragProfileTabUntilVisible(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.dragUntilVisible(
    finder,
    find.byKey(const ValueKey('profile-tab-scroll-view')),
    const Offset(0, -300),
  );
  await tester.ensureVisible(finder);
  await tester.pump();
}

Finder _profileInfoTile(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is CatchField &&
      (widget.title == label || widget.body == label) &&
      widget.variant == CatchFieldVariant.row &&
      !_isAnswerVisibilitySwitch(widget),
);

/// The "Profile answers guests see" switches share their answers' labels.
bool _isAnswerVisibilitySwitch(Widget widget) => switch (widget.key) {
  ValueKey<String>(:final value) => value.startsWith(
    'profile-answer-visibility-',
  ),
  _ => false,
};

Finder _editableTextForProfileField(String label) => find.descendant(
  of: _profileInfoTile(label),
  matching: find.byType(EditableText),
);

Finder _inlinePromptEditableText() => find.descendant(
  of: find.byKey(const ValueKey('profile-prompt-answer-0')),
  matching: find.byType(EditableText),
);

Finder _promptQuestionField(int index) =>
    find.byKey(ValueKey('profile-prompt-question-$index'));

Finder _promptAnswerField(int index) =>
    find.byKey(ValueKey('profile-prompt-answer-$index'));

Finder _promptAnswerEditableText(int index) => find.descendant(
  of: _promptAnswerField(index),
  matching: find.byType(EditableText),
);

Finder _promptInList(String title) =>
    find.descendant(of: find.byType(CatchSheet), matching: find.text(title));

String? _promptQuestion(WidgetTester tester, int index) =>
    tester.widget<CatchChoiceField<String>>(_promptQuestionField(index)).value;

Finder _catchChip(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is CatchChip && widget.mode != null && widget.label == label,
);

int _loadingCatchButtonCount(WidgetTester tester) => find
    .descendant(
      of: find.byKey(const ValueKey('catch-field-done')),
      matching: find.byKey(const ValueKey('catch-field-spinner')),
    )
    .evaluate()
    .length;

int _promptAnswerSavingCount(int index) => find
    .descendant(
      of: _promptAnswerField(index),
      matching: find.byKey(const ValueKey('catch-field-spinner')),
    )
    .evaluate()
    .length;

/// The photos sit on the page's margin with no box or line, under a title in
/// line with the text of the boxes below.
void _expectPhotosUnderPlainTitle(
  WidgetTester tester,
  Finder section, {
  double left = CatchSpacing.screenPx,
}) {
  final title = tester.getRect(
    find.descendant(of: section, matching: find.text('Photos')),
  );
  // The count beside the title drops under it where the two don't fit, as in
  // the wide letters of a test.
  final count = find.descendant(
    of: section,
    matching: find.textContaining('added'),
  );
  final headingBottom = count.evaluate().isEmpty
      ? title.bottom
      : math.max(title.bottom, tester.getRect(count).bottom);
  final grid = tester.getRect(
    find.descendant(of: section, matching: find.byType(GridView)),
  );
  expect(title.left, left + CatchSpacing.s4);
  expect(grid.left, left);
  expect(grid.top, greaterThan(headingBottom));
  expect(grid.top - headingBottom, lessThanOrEqualTo(CatchSpacing.s5));
  expect(
    find.descendant(of: section, matching: find.byType(CatchDivider)),
    findsNothing,
  );
}

Future<void> _blurPromptAnswer(WidgetTester tester, {int index = 0}) async {
  tester
      .widget<EditableText>(_promptAnswerEditableText(index))
      .focusNode
      .unfocus();
  await tester.pump();
}

Future<void> _tapInlineDone(WidgetTester tester) async {
  final doneButton = find.descendant(
    of: find.byKey(const ValueKey('catch-field-done')),
    matching: find.byType(TextButton),
  );
  tester.widget<TextButton>(doneButton).onPressed?.call();
  await tester.pump();
}

Future<void> _tapInlineCancel(WidgetTester tester) async {
  final cancelButton = find.descendant(
    of: find.byKey(const ValueKey('catch-field-cancel')),
    matching: find.byType(TextButton),
  );
  tester.widget<TextButton>(cancelButton).onPressed?.call();
  await tester.pump();
}

final _perfectRunPromptTitle = profilePromptDefinition(
  profilePromptPerfectEventId,
).title;

void main() {
  _registerProfileShellLayoutTests();
  _registerProfileEditingPromptsTests();
  _registerProfileChoiceEditorsTests();
}

Future<void> _pumpProfileSheet(WidgetTester tester) async {
  await pumpFeatureUi(tester);
}

const _nullableSingleChoiceFields = [
  (tileLabel: 'Education', firstLabel: 'High school'),
  (tileLabel: 'Religion', firstLabel: 'Hindu'),
  (tileLabel: 'Looking for', firstLabel: 'Long-term relationship'),
  (tileLabel: 'Drinking', firstLabel: 'Never'),
  (tileLabel: 'Smoking', firstLabel: 'Never'),
  (tileLabel: 'Workout', firstLabel: 'Never'),
  (tileLabel: 'Diet', firstLabel: 'Omnivore'),
  (tileLabel: 'Children', firstLabel: "Don't have"),
  (tileLabel: 'City', firstLabel: 'Mumbai'),
];

class _ProfileEditProviderPrimer extends ConsumerWidget {
  const _ProfileEditProviderPrimer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(uidProvider);
    return child;
  }
}

class _ProfileUploadFailureSeeder extends ConsumerStatefulWidget {
  const _ProfileUploadFailureSeeder();

  @override
  ConsumerState<_ProfileUploadFailureSeeder> createState() =>
      _ProfileUploadFailureSeederState();
}

class _ProfileUploadFailureSeederState
    extends ConsumerState<_ProfileUploadFailureSeeder> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      PhotoUploadController.uploadPhotoMutation.reset(ref);
      unawaited(
        PhotoUploadController.uploadPhotoMutation
            .run(ref, (tx) async {
              await tx
                  .get(photoUploadControllerProvider.notifier)
                  .savePhoto(index: 1, imageBytes: Uint8List(1));
            })
            .catchError((_) {}),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const ProfileEditScreen();
}

class _FailingProfileImageUploadRepository extends Fake
    implements ImageUploadRepository {
  @override
  Future<XFile?> pickImage({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
  }) async {
    return XFile('picked-profile-photo.jpg');
  }

  @override
  Future<UploadedImage> uploadUserProfilePhoto({
    required String uid,
    required int index,
    required XFile image,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    throw obviousOfflineException();
  }
}

class FakeProfileEditUserProfileRepository extends Fake
    implements UserProfileRepository {
  Completer<void>? updateCompleter;
  Object? updateError;
  UserProfile? latestProfile;
  String? updatedUid;
  Map<String, dynamic>? updatedFields;
  final List<Map<String, dynamic>> updateHistory = [];

  @override
  Future<UserProfile?> fetchUserProfile({required String? uid}) async =>
      latestProfile;

  @override
  Future<void> updateUserProfile({
    required String uid,
    required UpdateUserProfilePatch patch,
    String action = 'update_profile',
  }) async {
    updatedUid = uid;
    final fields = Map<String, dynamic>.from(patch.toFieldsJson());
    updatedFields = fields;
    updateHistory.add(fields);
    final error = updateError;
    if (error != null) throw error;
    final completer = updateCompleter;
    if (completer != null) await completer.future;

    final promptFields = fields['profilePrompts'];
    if (promptFields case final List<Object?> promptValues) {
      latestProfile = latestProfile?.copyWith(
        profilePrompts: [
          for (final promptValue in promptValues)
            ProfilePromptAnswer.fromJson(
              Map<String, dynamic>.from(promptValue! as Map),
            ),
        ],
      );
    }
  }
}

class _SilentErrorLogger extends ErrorLogger {
  _SilentErrorLogger() : super(crashReporter: null, shouldReportErrors: false);

  @override
  void log({
    required LogLevel level,
    required String message,
    Object? error,
    StackTrace? stackTrace,
    Map<String, String>? context,
  }) {}
}
