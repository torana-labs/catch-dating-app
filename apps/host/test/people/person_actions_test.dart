import 'dart:async';

import 'package:catch_account/account.dart';
import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_communication_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_screen.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/person_menu.dart';
import 'package:catch_host_app/people/widgets/person_tags_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';
import 'people_test_pump.dart';

const _org = 'organizer-1';
const _narrow = Size(320, 2400);

/// The contact actions a person's page runs, recorded; each waits on [gate]
/// and fails with [failure] when they are set.
class _Contacts extends Fake implements HostContactsRepository {
  Completer<void>? gate;
  Object? failure;
  final changes = <Map<String, Object?>>[];
  final notes = <Map<String, Object?>>[];
  final calls = <Map<String, Object?>>[];

  Future<void> _answer() async {
    if (gate case final gate?) await gate.future;
    if (failure case final failure?) throw failure;
  }

  @override
  Future<String> startContactConversation({
    required String organizerId,
    required String contactId,
  }) async {
    await _answer();
    return 'thread-1';
  }

  @override
  Future<void> mutateContact({
    required String organizerId,
    required String contactId,
    required int expectedRevision,
    String? displayNameOverride,
    bool clearDisplayNameOverride = false,
    String? phoneE164,
    bool updatePhoneE164 = false,
    String? email,
    bool updateEmail = false,
    bool? whatsappAdminSuppressed,
    bool? hidden,
    List<String>? manualTags,
  }) {
    changes.add({
      'contactId': contactId,
      'revision': expectedRevision,
      'name': ?displayNameOverride,
      if (updatePhoneE164) 'phone': phoneE164,
      if (updateEmail) 'email': email,
      'hidden': ?hidden,
      'tags': ?manualTags,
    });
    return _answer();
  }

  @override
  Future<HostCustomerNote> mutateContactNote({
    required String organizerId,
    required String contactId,
    required String noteId,
    required int expectedRevision,
    required String body,
  }) async {
    notes.add({'noteId': noteId, 'revision': expectedRevision, 'body': body});
    await _answer();
    return HostCustomerNote(
      noteId: noteId,
      body: body,
      authorUid: 'manager-1',
      createdAt: DateTime(2026, 10, 20),
      updatedAt: DateTime(2026, 10, 21),
      revision: expectedRevision + 1,
    );
  }

  @override
  Future<HostCustomerOutreach> recordContactOutreach({
    required String organizerId,
    required String contactId,
    required HostCustomerOutreachChannel channel,
    required HostCustomerOutreachOutcome outcome,
    String? note,
    DateTime? occurredAt,
  }) async {
    calls.add({'channel': channel, 'outcome': outcome, 'note': note});
    await _answer();
    return HostCustomerOutreach(
      outreachId: 'call-1',
      channel: channel,
      outcome: outcome,
      note: note,
      authorUid: 'manager-1',
      occurredAt: DateTime(2026, 10, 21),
      createdAt: DateTime(2026, 10, 21),
      updatedAt: DateTime(2026, 10, 21),
      revision: 1,
    );
  }
}

Exception _refusal(String code, String message) =>
    FirebaseFunctionsException(code: code, message: message);

/// A person the team added by hand, with no account.
const _addedByHand = HostAudienceContact(
  contactId: 'rk',
  displayName: 'Rhea Kapoor',
  phoneE164: '+919800000001',
  email: null,
  identityState: HostAudienceIdentityState.unlinked,
  identityConfidence: 'none',
  ambiguousCandidateCount: 0,
  attendedEventCount: 0,
  expectedEventCount: 0,
  lastAttendedAt: null,
  segments: {},
  whatsappStatus: HostAudiencePermissionStatus.unknown,
  whatsappAdminSuppressed: false,
  smsStatus: HostAudiencePermissionStatus.unknown,
  sourceCoverage: HostAudienceSourceCoverage.exact,
  revision: 4,
);

/// The same person with two tags.
final _tagged = HostAudienceContact(
  contactId: _addedByHand.contactId,
  displayName: _addedByHand.displayName,
  phoneE164: _addedByHand.phoneE164,
  email: null,
  identityState: HostAudienceIdentityState.unlinked,
  identityConfidence: 'none',
  ambiguousCandidateCount: 0,
  attendedEventCount: 0,
  expectedEventCount: 0,
  lastAttendedAt: null,
  segments: const {},
  whatsappStatus: HostAudiencePermissionStatus.unknown,
  whatsappAdminSuppressed: false,
  smsStatus: HostAudiencePermissionStatus.unknown,
  sourceCoverage: HostAudienceSourceCoverage.exact,
  manualTags: const [
    HostManualTag(tagId: 't1', label: 'Trivia regular'),
    HostManualTag(tagId: 't2', label: 'Vegetarian'),
  ],
  revision: 4,
);

/// The same person, added without a phone number.
const _addedByHandWithoutPhone = HostAudienceContact(
  contactId: 'rk',
  displayName: 'Rhea Kapoor',
  phoneE164: null,
  email: null,
  identityState: HostAudienceIdentityState.unlinked,
  identityConfidence: 'none',
  ambiguousCandidateCount: 0,
  attendedEventCount: 0,
  expectedEventCount: 0,
  lastAttendedAt: null,
  segments: {},
  whatsappStatus: HostAudiencePermissionStatus.unknown,
  whatsappAdminSuppressed: false,
  smsStatus: HostAudiencePermissionStatus.unknown,
  sourceCoverage: HostAudienceSourceCoverage.exact,
  revision: 4,
);

/// What the page says went wrong, where it was pressed.
final _failure = find.byType(CatchLocalizedErrorBanner);

Future<void> _pumpApp(
  WidgetTester tester,
  Widget home, {
  required List<Override> overrides,
  Size size = peoplePhone,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      retry: (_, _) => null,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: catchNoticeOverlayBuilder(context, child),
        ),
        home: home,
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

/// Opens the person's page over a page to go back to.
Future<_Contacts> _openPerson(
  WidgetTester tester, {
  HostAudienceContact contact = _addedByHand,
  bool linkedAccount = false,
  Object? readError,
  Object? Function()? readAgain,
  Size size = peoplePhone,
  double textScale = 1,
  Stream<HostContactCalls>? calls,
  List<Override> more = const [],
}) async {
  final contacts = _Contacts();
  final detail = peopleDetail();
  await _pumpApp(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                const HostPersonScreen(organizerId: _org, contactId: 'rk'),
          ),
        ),
        child: const Text('Open person'),
      ),
    ),
    size: size,
    textScale: textScale,
    overrides: [
      hostContactsRepositoryProvider.overrideWithValue(contacts),
      uidProvider.overrideWithValue(const AsyncData('manager-1')),
      hostContactSummaryRowProvider(_org, 'rk').overrideWith(
        (ref) => switch (readAgain == null ? readError : readAgain()) {
          null => Stream.value((
            contact: contact,
            linkedAccount: linkedAccount,
          )),
          final error => Stream.error(error),
        },
      ),
      hostContactDetailFactsProvider(_org, 'rk').overrideWith(
        (ref) => Stream.value(
          HostContactDetailFacts(
            traits: detail.traits,
            revenue: detail.revenue,
            events: detail.events,
            eventsTruncated: false,
          ),
        ),
      ),
      hostContactNotesProvider(_org, 'rk').overrideWith(
        (ref) => Stream.value((notes: detail.notes, truncated: false)),
      ),
      hostContactCallsProvider(_org, 'rk').overrideWith(
        (ref) =>
            calls ??
            Stream.value((
              calls: const <HostCustomerOutreach>[],
              truncated: false,
            )),
      ),
      ...more,
    ],
  );
  await tester.tap(find.text('Open person'));
  await pumpFeatureUi(tester);
  return contacts;
}

Future<void> _pick(WidgetTester tester, String action) async {
  await tester.tap(find.bySemanticsLabel('More actions'));
  await pumpFeatureUi(tester);
  await tester.tap(find.text(action));
  await pumpFeatureUi(tester);
  // The menu is gone, not waiting behind the sheet.
  expect(find.text('Add a note'), findsNothing);
}

/// Two taps with no frame between them, as a fast double tap lands.
Future<void> _tapTwice(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  final at = tester.getCenter(button);
  await tester.tapAt(at);
  await tester.tapAt(at);
  await tester.pump();
  await tester.tapAt(at);
  await tester.pump();
}

Finder _key(String key) => find.byKey(ValueKey<String>(key));
Finder _input(String key) =>
    find.descendant(of: _key(key), matching: find.byType(EditableText));

/// The button that confirms in the remove dialog.
Finder get _confirmRemove => find.descendant(
  of: find.byType(CatchDialog<bool>),
  matching: find.text('Remove'),
);

Future<void> _editNote(WidgetTester tester, String body) async {
  await tester.ensureVisible(_key('host-person-edit-note'));
  await tester.tap(_key('host-person-edit-note'));
  await pumpFeatureUi(tester);
  await tester.enterText(
    find.descendant(
      of: find.byType(CatchSheet),
      matching: find.byType(EditableText),
    ),
    body,
  );
  await tester.pump();
}

Future<void> _pickOutcome(WidgetTester tester, String outcome) async {
  await tester.ensureVisible(find.text(outcome));
  await tester.tap(find.text(outcome));
  await pumpFeatureUi(tester);
}

/// The by-hand commands the page runs; [failure] refuses the next message.
class _ByHand extends Fake implements HostCommunicationRepository {
  Object? failure;
  final prepared = <Map<String, Object?>>[];

  @override
  Future<HostManualSendTask> prepareManualSendTask({
    required String organizerId,
    required String contactId,
    required String requestId,
    required String prefillText,
  }) async {
    prepared.add({
      'contactId': contactId,
      'requestId': requestId,
      'text': prefillText,
    });
    if (failure case final failure?) throw failure;
    return HostManualSendTask(
      organizerId: organizerId,
      taskId: 'task-1',
      contactId: contactId,
      displayName: 'Rhea Kapoor',
      status: HostManualSendTaskStatus.queued,
      active: true,
      revision: 1,
      phoneE164: '+919800000001',
      prefillText: prefillText,
      openCount: 0,
      openedAt: null,
      createdAt: DateTime(2026, 11, 26, 9),
      updatedAt: DateTime(2026, 11, 26, 9),
      expiresAt: DateTime(2026, 12, 26, 9),
    );
  }
}

class _Whatsapp extends Fake implements HostWhatsappRepository {}

class _Campaigns extends Fake implements HostCampaignRepository {}

class _Events extends Fake implements EventRepository {
  int ids = 0;

  @override
  String generateId() => 'request-${++ids}';
}

void main() {
  setUpAll(loadCatchTestFonts);

  group('Calls', () {
    testWidgets('the calls the team logged show how they went', (tester) async {
      await _openPerson(
        tester,
        calls: Stream.value((
          calls: [
            HostCustomerOutreach(
              outreachId: 'call-1',
              channel: HostCustomerOutreachChannel.phoneCall,
              outcome: HostCustomerOutreachOutcome.leftMessage,
              note: 'Asked about the January list.',
              authorUid: 'manager-1',
              occurredAt: DateTime(2026, 10, 21),
              createdAt: DateTime(2026, 10, 21),
              updatedAt: DateTime(2026, 10, 21),
              revision: 1,
            ),
          ],
          truncated: false,
        )),
      );
      expect(find.text('Calls'), findsOneWidget);
      expect(_key('host-person-call-call-1'), findsOneWidget);
      expect(
        find.textContaining('Asked about the January list.'),
        findsOneWidget,
      );
    });

    testWidgets('no calls, no section', (tester) async {
      await _openPerson(tester);
      expect(find.text('Calls'), findsNothing);
    });

    testWidgets('a failed read says so and keeps the page', (tester) async {
      await _openPerson(tester, calls: Stream.error(StateError('offline')));
      expect(find.text('Rhea Kapoor'), findsWidgets);
      expect(
        find.text('We couldn’t load the calls logged with them.'),
        findsOneWidget,
      );
    });
  });

  group('WhatsApp by hand', () {
    Future<void> write(WidgetTester tester, String text) async {
      await tester.enterText(
        find.descendant(
          of: find.byType(CatchSheet),
          matching: find.byType(EditableText),
        ),
        text,
      );
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await pumpFeatureUi(tester);
    }

    testWidgets('prepares the message once and offers to open WhatsApp', (
      tester,
    ) async {
      final byHand = _ByHand()..failure = _refusal('unavailable', 'Try again.');
      await _openPerson(
        tester,
        more: [
          hostCommunicationRepositoryProvider.overrideWithValue(byHand),
          hostWhatsappRepositoryProvider.overrideWithValue(_Whatsapp()),
          hostCampaignRepositoryProvider.overrideWithValue(_Campaigns()),
          eventRepositoryProvider.overrideWithValue(_Events()),
        ],
      );
      await _pick(tester, 'Write on WhatsApp');
      await write(tester, 'See you on Saturday!');
      expect(find.text('Continue'), findsOneWidget, reason: 'It failed');

      byHand.failure = null;
      await tester.tap(find.text('Continue'));
      await pumpFeatureUi(tester);
      expect(byHand.prepared, [
        for (var attempt = 0; attempt < 2; attempt++)
          {
            'contactId': 'rk',
            'requestId': 'request-1',
            'text': 'See you on Saturday!',
          },
      ]);
      expect(find.text('Open WhatsApp'), findsOneWidget);
    });

    testWidgets('someone with no number is not offered it', (tester) async {
      await _openPerson(tester, contact: _addedByHandWithoutPhone);
      await tester.tap(find.bySemanticsLabel('More actions'));
      await pumpFeatureUi(tester);
      expect(find.text('Log a call'), findsOneWidget);
      expect(find.text('Write on WhatsApp'), findsNothing);
    });
  });

  group('Edit note', () {
    testWidgets('saves the changed text once against its revision', (
      tester,
    ) async {
      final contacts = await _openPerson(tester);
      contacts.gate = Completer();
      await _editNote(tester, 'Writes a round in December.');
      await _tapTwice(tester, find.text('Save note'));

      expect(contacts.notes, [
        {'noteId': 'n1', 'revision': 1, 'body': 'Writes a round in December.'},
      ]);
      contacts.gate!.complete();
      await pumpFeatureUi(tester);
      expect(find.text('Save note'), findsNothing);
      expect(find.text('Rhea Kapoor'), findsWidgets);
    });

    testWidgets('a refusal keeps the sheet and what was typed', (tester) async {
      final contacts = await _openPerson(tester);
      contacts.failure = _refusal(
        'aborted',
        'This note changed. Open it again.',
      );
      await _editNote(tester, 'Writes a round in December.');
      await tester.tap(find.text('Save note'));
      await pumpFeatureUi(tester);

      expect(find.text('This note changed. Open it again.'), findsOneWidget);
      expect(find.text('Writes a round in December.'), findsOneWidget);
      expect(find.text('Save note'), findsOneWidget);
    });
  });

  group('Log a call', () {
    testWidgets('needs what happened, then logs one phone call', (
      tester,
    ) async {
      final contacts = await _openPerson(tester);
      await _pick(tester, 'Log a call');
      await tester.tapAt(tester.getCenter(_key('host-person-call-save')));
      expect(contacts.calls, isEmpty);

      await _pickOutcome(tester, 'Left a message');
      await tester.enterText(
        _input('host-person-call-note'),
        ' Call back Friday ',
      );
      contacts.gate = Completer();
      await _tapTwice(tester, _key('host-person-call-save'));
      expect(contacts.calls, [
        {
          'channel': HostCustomerOutreachChannel.phoneCall,
          'outcome': HostCustomerOutreachOutcome.leftMessage,
          'note': 'Call back Friday',
        },
      ]);

      contacts.gate!.complete();
      await pumpFeatureUi(tester);
      expect(find.text('Call logged'), findsOneWidget);
      expect(_key('host-person-call-save'), findsNothing);
    });

    testWidgets('a refusal keeps the sheet open', (tester) async {
      final contacts = await _openPerson(tester);
      contacts.failure = _refusal(
        'resource-exhausted',
        'Too many calls logged. Try again in a minute.',
      );
      await _pick(tester, 'Log a call');
      await _pickOutcome(tester, 'No answer');
      await tester.tap(_key('host-person-call-save'));
      await pumpFeatureUi(tester);

      expect(
        find.text('Too many calls logged. Try again in a minute.'),
        findsOneWidget,
      );
      expect(find.text('Call logged'), findsNothing);
      expect(_key('host-person-call-save'), findsOneWidget);
    });
  });

  group('Change details', () {
    testWidgets('sends only what changed, once', (tester) async {
      final contacts = await _openPerson(tester);
      await _pick(tester, 'Change details');
      await tester.enterText(_input('host-person-details-name'), 'Rhea K');
      await tester.enterText(
        _input('host-person-details-email'),
        'rhea@example.com',
      );
      contacts.gate = Completer();
      await _tapTwice(tester, _key('host-person-details-save'));

      expect(contacts.changes, [
        {
          'contactId': 'rk',
          'revision': 4,
          'name': 'Rhea K',
          'email': 'rhea@example.com',
        },
      ]);
      contacts.gate!.complete();
      await pumpFeatureUi(tester);
      expect(_key('host-person-details-save'), findsNothing);
    });

    testWidgets('keeps one way to reach them and a real name', (tester) async {
      final contacts = await _openPerson(tester);
      await _pick(tester, 'Change details');
      await tester.enterText(_input('host-person-details-phone'), '');
      await tester.tap(_key('host-person-details-save'));
      await pumpFeatureUi(tester);
      expect(find.byType(CatchNotice), findsOneWidget);

      await tester.enterText(_input('host-person-details-name'), ' ');
      await tester.tap(_key('host-person-details-save'));
      await pumpFeatureUi(tester);
      expect(contacts.changes, isEmpty);
    });

    testWidgets('someone with an account changes only the name', (
      tester,
    ) async {
      final contacts = await _openPerson(
        tester,
        contact: peopleContact('rk', 'Rhea Kapoor', nights: 6),
        linkedAccount: true,
      );
      await _pick(tester, 'Change details');
      expect(_key('host-person-details-phone'), findsNothing);
      expect(_key('host-person-details-email'), findsNothing);
      await tester.enterText(_input('host-person-details-name'), 'Rhea K');
      await tester.tap(_key('host-person-details-save'));
      await pumpFeatureUi(tester);

      expect(contacts.changes, [
        {'contactId': 'rk', 'revision': 1, 'name': 'Rhea K'},
      ]);
    });

    testWidgets('the server’s refusal shows and nothing typed is lost', (
      tester,
    ) async {
      const refused =
          'Only unlinked contacts added by your team can change contact '
          'details.';
      final contacts = await _openPerson(tester);
      contacts.failure = _refusal('failed-precondition', refused);
      await _pick(tester, 'Change details');
      await tester.enterText(_input('host-person-details-phone'), '9800000002');
      await tester.tap(_key('host-person-details-save'));
      await pumpFeatureUi(tester);

      expect(find.text(refused), findsOneWidget);
      expect(find.text('9800000002'), findsOneWidget);
    });
  });

  testWidgets('tags can be taken away again, and stay picked when the save is '
      'refused', (tester) async {
    final contacts = await _openPerson(tester, contact: _tagged);
    await tester.ensureVisible(_key('host-person-edit-tags'));
    await tester.tap(_key('host-person-edit-tags'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Vegetarian'));
    await tester.pump();
    contacts.failure = _refusal('permission-denied', 'denied');
    await tester.tap(find.text('Save tags'));
    await pumpFeatureUi(tester);
    expect(find.text('Save tags'), findsOneWidget);

    contacts.failure = null;
    await tester.tap(find.text('Save tags'));
    await pumpFeatureUi(tester);
    expect(find.text('Save tags'), findsNothing);
    expect(contacts.changes.last, {
      'contactId': 'rk',
      'revision': 4,
      'tags': ['Trivia regular'],
    });
  });

  testWidgets('the same sheet adds tags, up to five', (tester) async {
    final contacts = await _openPerson(tester, contact: _tagged);
    await tester.ensureVisible(_key('host-person-edit-tags'));
    await tester.tap(_key('host-person-edit-tags'));
    await pumpFeatureUi(tester);
    expect(
      find.text('5 tags is the most one person can have.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Vegetarian'));
    final field = find.descendant(
      of: find.byType(HostPersonTagsSheet),
      matching: find.byType(EditableText),
    );
    for (final tag in ['Brings friends', 'Early', 'Late']) {
      await tester.enterText(field, tag);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    // The last one is saved as it was typed, without the done key.
    await tester.enterText(field, ' Helps set up ');
    await tester.pump();
    await tester.tap(find.text('Save tags'));
    await pumpFeatureUi(tester);
    expect(contacts.changes.single['tags'], [
      'Trivia regular',
      'Brings friends',
      'Early',
      'Late',
      'Helps set up',
    ]);
  });

  group('Remove', () {
    testWidgets('says what happens, removes once and leaves the page', (
      tester,
    ) async {
      final contacts = await _openPerson(tester);
      await _pick(tester, 'Remove');
      expect(find.text('Remove Rhea Kapoor?'), findsOneWidget);
      expect(
        find.textContaining('Their bookings, payments and notes are kept'),
        findsOneWidget,
      );
      contacts.gate = Completer();
      await _tapTwice(tester, _confirmRemove);
      // The menu's spinner turns until it is done.
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
      expect(contacts.changes, [
        {'contactId': 'rk', 'revision': 4, 'hidden': true},
      ]);

      contacts.gate!.complete();
      await pumpFeatureUi(tester);
      expect(find.text('Rhea Kapoor is removed from People'), findsOneWidget);
      expect(find.byType(HostPersonScreen), findsNothing);
      expect(find.text('Open person'), findsOneWidget);
    });

    testWidgets('backing out of the question removes nobody', (tester) async {
      final contacts = await _openPerson(tester);
      await _pick(tester, 'Remove');
      await tester.tap(find.text('Cancel'));
      await pumpFeatureUi(tester);

      expect(contacts.changes, isEmpty);
      expect(find.byType(HostPersonScreen), findsOneWidget);
    });

    testWidgets('someone who may no longer do it sees why and stays', (
      tester,
    ) async {
      final contacts = await _openPerson(tester);
      contacts.failure = _refusal('permission-denied', 'denied');
      await _pick(tester, 'Remove');
      await tester.tap(_confirmRemove);
      await pumpFeatureUi(tester);

      expect(contacts.changes, hasLength(1));
      expect(find.byType(HostPersonScreen), findsOneWidget);
      expect(find.text('Rhea Kapoor is removed from People'), findsNothing);
      expect(_failure, findsOneWidget);
    });
  });

  testWidgets('a team member who may not read the person gets no actions', (
    tester,
  ) async {
    await _openPerson(
      tester,
      readError: _refusal('permission-denied', 'denied'),
    );

    expect(find.byType(HostPersonScreen), findsOneWidget);
    expect(find.byType(HostPersonMenu), findsNothing);
    expect(_key('host-person-edit-note'), findsNothing);
  });

  testWidgets('every action fits 320 wide at twice the text size', (
    tester,
  ) async {
    await _openPerson(tester, size: _narrow, textScale: 2);
    expect(tester.takeException(), isNull);
    await _editNote(tester, 'Writes a round.');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Save note'));
    await pumpFeatureUi(tester);
    for (final (action, shown) in [
      ('Log a call', 'What happened'),
      ('Change details', 'Save changes'),
      ('Remove', 'Remove Rhea Kapoor?'),
    ]) {
      await _pick(tester, action);
      expect(find.text(shown), findsWidgets, reason: action);
      expect(tester.takeException(), isNull, reason: action);
      Navigator.of(
        tester.element(find.text(shown).hitTestable()),
        rootNavigator: true,
      ).pop();
      await pumpFeatureUi(tester);
    }
  });

  testWidgets('beside the list, the pane has the same actions and removing '
      'closes it', (tester) async {
    final contacts = _Contacts();
    await _pumpApp(
      tester,
      const HostPeopleScreen(initialContactId: 'rk'),
      size: peopleDesktop,
      overrides: [
        ...hostPeopleCaptureOverrides(),
        // Whoever is next in the list opens in their place.
        for (final person in peopleContacts)
          if (person.contactId != 'rk')
            hostPersonControllerProvider(
              _org,
              person.contactId,
            ).overrideWithValue(const HostPersonState.loading()),
        appClockProvider.overrideWithValue(AppClock.custom(() => peopleNow)),
        hostContactsRepositoryProvider.overrideWithValue(contacts),
        uidProvider.overrideWithValue(const AsyncData('manager-1')),
      ],
    );
    expect(_key('host-person-edit-note'), findsOneWidget);
    await _pick(tester, 'Remove');
    await tester.tap(_confirmRemove);
    await pumpFeatureUi(tester);

    expect(contacts.changes.single['hidden'], isTrue);
    expect(find.text('Rhea Kapoor is removed from People'), findsOneWidget);
    expect(_key('host-person-edit-note'), findsNothing);
  });

  testWidgets('a person who could not be read is read again', (tester) async {
    var reads = 0;
    await _openPerson(
      tester,
      readAgain: () => reads++ == 0 ? StateError('offline') : null,
    );
    expect(find.text('Rhea Kapoor'), findsNothing);
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Rhea Kapoor'), findsWidgets);
  });

  testWidgets('a refused removal is in view wherever the page was scrolled', (
    tester,
  ) async {
    final contacts = await _openPerson(tester, size: const Size(390, 500));
    contacts.failure = _refusal('permission-denied', 'denied');
    await tester.drag(find.text('Coming since March'), const Offset(0, -700));
    await pumpFeatureUi(tester);
    await _pick(tester, 'Remove');
    await tester.tap(_confirmRemove);
    await pumpFeatureUi(tester);
    expect(_failure.hitTestable(), findsOneWidget);
  });

  testWidgets('a conversation that could not open says why until the next '
      'try', (tester) async {
    final contacts = await _openPerson(tester);
    contacts.failure = _refusal('permission-denied', 'denied');
    await tester.tap(find.text('Message'));
    await pumpFeatureUi(tester);
    expect(_failure, findsOneWidget);
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(_failure, findsOneWidget);

    contacts.gate = Completer();
    await tester.tap(find.text('Message'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
    expect(_failure, findsNothing);
    contacts.gate!.complete();
    await pumpFeatureUi(tester);
  });

  testWidgets('beside the list, what went wrong with one person is not said '
      'about the next', (tester) async {
    final contacts = _Contacts();
    await _pumpApp(
      tester,
      const HostPeopleScreen(initialContactId: 'rk'),
      size: peopleDesktop,
      overrides: [
        ...hostPeopleCaptureOverrides(),
        hostPersonControllerProvider(
          peopleOrganizer.id,
          'as',
        ).overrideWithValue(personState()),
        hostPersonControllerProvider(
          peopleOrganizer.id,
          'dp',
        ).overrideWithValue(personState()),
        appClockProvider.overrideWithValue(AppClock.custom(() => peopleNow)),
        hostContactsRepositoryProvider.overrideWithValue(contacts),
        uidProvider.overrideWithValue(const AsyncData('manager-1')),
      ],
    );
    contacts.failure = _refusal('permission-denied', 'denied');
    await tester.tap(find.text('Message'));
    await pumpFeatureUi(tester);
    expect(_failure, findsOneWidget);

    await tester.tap(find.text('Aanya Sharma'));
    await pumpFeatureUi(tester);
    expect(_failure, findsNothing);
    expect(find.byType(CatchNotice), findsNothing);

    // One that fails after the host went on is said over the app instead.
    contacts.gate = Completer();
    await tester.tap(find.text('Message'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
    await tester.tap(find.text('Dev Patel'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    contacts.gate!.complete();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    expect(_failure, findsNothing);
    expect(find.byType(CatchNotice), findsOneWidget);
  });
}
