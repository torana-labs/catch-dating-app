// Review captures for Your forms and the review of one form. Synthetic
// organisers and answers only.

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/profile/form_profile_review_screen.dart';
import 'package:catch_consumer_app/profile/form_profiles_controller.dart';
import 'package:catch_consumer_app/profile/form_profiles_screen.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final youFormsCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'form_profiles_list',
    routeIds: const <String>['formProfilesScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: <Object>[
      formProfilesControllerProvider.overrideWith(_CaptureForms.new),
    ],
    builder: (context) => const FormProfilesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'form_profiles_more',
    routeIds: const <String>['formProfilesScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: <Object>[
      formProfilesControllerProvider.overrideWith(_CaptureMoreForms.new),
    ],
    builder: (context) => const FormProfilesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'form_profiles_more_failed',
    routeIds: const <String>['formProfilesScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: <Object>[
      formProfilesControllerProvider.overrideWith(_CaptureMoreFormsFailed.new),
    ],
    builder: (context) => const FormProfilesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'form_profiles_empty',
    routeIds: const <String>['formProfilesScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: <Object>[
      formProfilesControllerProvider.overrideWith(_CaptureNoForms.new),
    ],
    builder: (context) => const FormProfilesScreen(),
  ),
  ScreenCaptureEntry(
    id: 'form_profile_review',
    routeIds: const <String>['formProfileReviewScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: <Object>[
      uidProvider.overrideWith((ref) => Stream.value('capture-guest')),
      formProfileReviewProvider(
        _review.responseId,
      ).overrideWith((ref) => Stream.value(_review)),
    ],
    builder: (context) =>
        FormProfileReviewScreen(responseId: _review.responseId),
  ),
];

class _CaptureForms extends FormProfilesController {
  @override
  Future<FormProfilesState> build() async =>
      FormProfilesState(page: FormProfilePage(items: _forms, nextCursor: null));
}

class _CaptureMoreForms extends FormProfilesController {
  @override
  Future<FormProfilesState> build() async => FormProfilesState(
    page: FormProfilePage(items: _forms, nextCursor: 'next'),
  );
}

class _CaptureMoreFormsFailed extends FormProfilesController {
  @override
  Future<FormProfilesState> build() async => FormProfilesState(
    page: FormProfilePage(items: _forms, nextCursor: 'next'),
    error: StateError('capture'),
  );
}

class _CaptureNoForms extends FormProfilesController {
  @override
  Future<FormProfilesState> build() async => FormProfilesState(
    page: FormProfilePage(items: const [], nextCursor: null),
  );
}

final _forms = <FormProfileSummary>[
  FormProfileSummary(
    responseId: 'sunday-run',
    organizerId: 'lantern-lane',
    formTitle: 'Join the Sunday run',
    organizerName: 'Lantern Lane Social',
    submittedAt: DateTime(2026, 11, 2),
    claimedAt: null,
    cardFieldCount: 0,
  ),
  FormProfileSummary(
    responseId: 'supper-waitlist',
    organizerId: 'khar-table',
    formTitle: 'Supper club waitlist',
    organizerName: 'Khar Table',
    submittedAt: DateTime(2026, 10, 29),
    claimedAt: DateTime(2026, 10, 30),
    cardFieldCount: 2,
  ),
  FormProfileSummary(
    responseId: 'trivia-feedback',
    organizerId: 'lantern-lane',
    formTitle: 'How was trivia?',
    organizerName: 'Lantern Lane Social',
    submittedAt: DateTime(2026, 10, 28),
    claimedAt: DateTime(2026, 10, 28),
    cardFieldCount: 0,
  ),
];

final _review = FormProfileReview(
  responseId: 'sunday-run',
  organizerId: 'lantern-lane',
  formTitle: 'Join the Sunday run',
  organizerName: 'Lantern Lane Social',
  profileRevision: 0,
  intakeRevision: 1,
  termsVersion: 'profile-claim-v1',
  fields: [
    FormProfileField(
      questionId: 'occupation',
      destination: FormProfileDestination.catchProfile,
      canonicalFieldId: 'occupation',
      label: 'What do you do?',
      kind: 'shortText',
      value: 'Architect',
    ),
    FormProfileField(
      questionId: 'pace',
      destination: FormProfileDestination.organizerCard,
      canonicalFieldId: null,
      label: 'Your usual 5K pace',
      kind: 'shortText',
      value: 'About 6 minutes a kilometre',
    ),
  ],
  selectedCardQuestionIds: const [],
  currentProfile: const {
    'displayName': 'Aanya',
    'dateOfBirth': '1998-12-31',
    'gender': 'woman',
  },
  currentLinkedinUrl: null,
  cardRevision: 0,
  claimedAt: null,
);
