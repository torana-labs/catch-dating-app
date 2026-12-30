import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_customer_timeline.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/person_history_section.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/people/people_fixtures.dart';
import 'people_test_pump.dart';

HostCustomerWhatsappPermission _permission(
  HostAudiencePermissionStatus status, {
  HostCustomerPermissionEvidenceStatus evidence =
      HostCustomerPermissionEvidenceStatus.unavailable,
  Map<String, HostCustomerWhatsappPurposePermission> purposes = const {},
}) => HostCustomerWhatsappPermission(
  status: status,
  evidenceStatus: evidence,
  receiptId: null,
  source: null,
  sourceFormId: null,
  sourceFormTitle: null,
  decisionAt: null,
  identityStrength: null,
  purposes: purposes,
);

HostAudienceContactDetail _record({
  required List<HostCustomerTimelineEntry> timeline,
  HostCustomerTimelineCoverageValue sends =
      HostCustomerTimelineCoverageValue.exact,
}) {
  final base = peopleDetail();
  return HostAudienceContactDetail(
    organizerId: base.organizerId,
    contactId: base.contactId,
    displayName: base.displayName,
    sourceDisplayName: base.sourceDisplayName,
    displayNameOverride: null,
    phoneE164: null,
    email: null,
    linkedAccount: true,
    identityState: base.identityState,
    identityConfidence: base.identityConfidence,
    ambiguousCandidateCount: 0,
    whatsappAdminSuppressed: false,
    whatsappPermission: base.whatsappPermission,
    origins: const [],
    originsTruncated: false,
    traits: base.traits,
    revenue: base.revenue,
    events: const [],
    eventsTruncated: false,
    timeline: timeline,
    timelineTruncated: false,
    timelineCoverage: HostCustomerTimelineCoverage(
      forms: HostCustomerTimelineCoverageValue.exact,
      events: HostCustomerTimelineCoverageValue.exact,
      sends: sends,
      replies: HostCustomerTimelineCoverageValue.partial,
      outreach: HostCustomerTimelineCoverageValue.exact,
    ),
    revision: 1,
  );
}

Future<void> _pump(
  WidgetTester tester, {
  HostPersonHistory? history,
  HostAudienceContactDetail? detail,
  VoidCallback? onRetryHistory,
  ValueChanged<HostCustomerNote>? onEditNote,
}) => pumpPeopleBody(
  tester,
  CatchPageBody(
    child: HostPersonBody(
      state: personState(detail: detail, history: history),
      onEditNote: onEditNote,
      onMessage: () {},
      onAddTag: () {},
      onRetryHistory: onRetryHistory ?? () {},
      onRetry: () {},
      onRetryCalls: () {},
    ),
  ),
);

Finder _row(String id) => find.byKey(ValueKey<String>('host-person-$id'));

Finder _in(String id, String text) =>
    find.descendant(of: _row(id), matching: find.textContaining(text));

void main() {
  test('messages keep what was written or sent, newest first, and leave out '
      'a message by hand that nobody opened', () {
    final history = HostPersonHistory.fromRecord(
      _record(
        timeline: [
          personSend('old', 'Trivia', DateTime(2026, 9)),
          HostCustomerFormTimelineEntry(
            timelineId: 'form',
            occurredAt: DateTime(2026, 9, 2),
            responseId: 'r',
            formId: 'f',
            formTitle: 'Sign-up',
            action: HostCustomerFormTimelineAction.submitted,
            answeredQuestionCount: 3,
          ),
          personSend(
            'never',
            'Rhea Kapoor',
            DateTime(2026, 10, 5),
            kind: HostCustomerTimelineSendKind.manualHandoff,
            observation: HostCustomerTimelineObservation.notSent,
          ),
          personReply('new', 'Hi', DateTime(2026, 10)),
        ],
      ),
    );
    expect(history.messages.map((m) => m.timelineId), ['new', 'old']);
    // Replies are only ever read from the app and WhatsApp, so the server
    // always calls them partial; that alone is not a gap.
    expect(history.messagesPartial, isFalse);
  });

  test('messages that could not all be read say so', () {
    for (final sends in [
      HostCustomerTimelineCoverageValue.partial,
      HostCustomerTimelineCoverageValue.unavailable,
    ]) {
      expect(
        HostPersonHistory.fromRecord(
          _record(timeline: const [], sends: sends),
        ).messagesPartial,
        isTrue,
      );
    }
  });

  testWidgets('a person shows their last three messages, then the rest', (
    tester,
  ) async {
    await _pump(tester);
    expect(_in('message-m1', 'They wrote'), findsOneWidget);
    expect(_in('message-m1', 'save me a seat'), findsOneWidget);
    expect(_in('message-m2', 'You wrote'), findsOneWidget);
    expect(_in('message-m3', 'Update to guests · Sent'), findsOneWidget);
    expect(_row('message-m4'), findsNothing);

    await tester.ensureVisible(_row('more-messages'));
    await tester.tap(_row('more-messages'));
    await tester.pump();
    expect(_in('message-m4', 'Group message · Not delivered'), findsOneWidget);
    expect(_row('more-messages'), findsNothing);
  });

  testWidgets('a WhatsApp message by hand says only what a teammate said', (
    tester,
  ) async {
    await _pump(
      tester,
      history: HostPersonHistory(
        status: HostPersonHistoryStatus.ready,
        messages: [
          for (final (id, seen) in [
            ('marked', HostCustomerTimelineObservation.hostAssertion),
            ('opened', HostCustomerTimelineObservation.hostOpened),
          ])
            personSend(
              id,
              'Rhea Kapoor',
              DateTime(2026, 10, 5),
              kind: HostCustomerTimelineSendKind.manualHandoff,
              observation: seen,
            ),
        ],
      ),
    );
    expect(_in('message-marked', 'Marked as sent'), findsOneWidget);
    expect(_in('message-opened', 'not marked as sent'), findsOneWidget);
  });

  testWidgets('where they came from names the form or the event', (
    tester,
  ) async {
    await _pump(tester);
    expect(_in('origin-form', 'From a form'), findsOneWidget);
    expect(_in('origin-form', 'Supper club sign-up'), findsOneWidget);
    expect(
      _in('origin-booking', 'From an ${Brand.name} booking'),
      findsOneWidget,
    );
    expect(_in('origin-booking', 'Tuesday Trivia'), findsOneWidget);
  });

  testWidgets('WhatsApp shows each recorded answer with its form and date', (
    tester,
  ) async {
    await _pump(tester);
    expect(_in('whatsapp-marketing', 'Agreed'), findsOneWidget);
    expect(
      _in('whatsapp-marketing', 'Agreed · Supper club sign-up, '),
      findsOneWidget,
    );
    expect(_in('whatsapp-eventOperations', 'Said no'), findsOneWidget);
    // The form belongs to the first answer only.
    expect(_in('whatsapp-eventOperations', 'Supper club'), findsNothing);
    expect(_row('whatsapp-any'), findsNothing);
  });

  testWidgets('no recorded answer is never shown as a yes or a no', (
    tester,
  ) async {
    await _pump(
      tester,
      history: HostPersonHistory(
        status: HostPersonHistoryStatus.ready,
        permission: _permission(HostAudiencePermissionStatus.unknown),
      ),
    );
    expect(_in('whatsapp-any', 'Not on record'), findsOneWidget);
    expect(find.textContaining('Agreed'), findsNothing);
    expect(find.textContaining('Said no'), findsNothing);
  });

  testWidgets('a yes without proof, or for another number, says so', (
    tester,
  ) async {
    await _pump(
      tester,
      detail: peopleDetail(whatsappPaused: true),
      history: HostPersonHistory(
        status: HostPersonHistoryStatus.ready,
        permission: _permission(
          HostAudiencePermissionStatus.optedIn,
          purposes: {
            'marketing': HostCustomerWhatsappPurposePermission(
              status: HostAudiencePermissionStatus.optedIn,
              evidenceStatus: HostCustomerPermissionEvidenceStatus.incomplete,
              receiptId: null,
              decisionAt: DateTime(2026, 9),
              deliveryAvailable: false,
            ),
          },
        ),
      ),
    );
    expect(
      _in('whatsapp-marketing', 'No record of how they answered'),
      findsOneWidget,
    );
    expect(
      _in('whatsapp-marketing', 'Can’t be used for the number you have'),
      findsOneWidget,
    );
    expect(
      find.text('Your team has stopped WhatsApp messages to them.'),
      findsOneWidget,
    );
  });

  testWidgets('history that fails leaves the page and offers a retry', (
    tester,
  ) async {
    var retries = 0;
    await _pump(
      tester,
      history: const HostPersonHistory(status: HostPersonHistoryStatus.error),
      onRetryHistory: () => retries++,
    );
    expect(find.text('Nights with you'), findsOneWidget);
    // The directory row still has the plain answer.
    expect(_in('whatsapp-any', 'Agreed'), findsOneWidget);
    // Neither part vanishes or says there is nothing: each has its own retry.
    expect(find.byType(HostPersonOriginsSection), findsOneWidget);
    expect(find.text('Try again'), findsNWidgets(2));
    for (final part in [HostPersonMessagesSection, HostPersonOriginsSection]) {
      final retry = find.descendant(
        of: find.byType(part),
        matching: find.text('Try again'),
      );
      await tester.ensureVisible(retry);
      await tester.tap(retry);
    }
    expect(retries, 2);
  });

  testWidgets('a date from another year names its year', (tester) async {
    final last = DateTime(DateTime.now().year - 1, 9, 14);
    await _pump(
      tester,
      history: HostPersonHistory(
        status: HostPersonHistoryStatus.ready,
        messages: [personReply('old', 'Hi', last)],
      ),
    );
    expect(_in('message-old', 'Sep 14, ${last.year}'), findsOneWidget);
  });

  testWidgets('older notes open under the latest, each with its own edit', (
    tester,
  ) async {
    final edited = <String>[];
    await _pump(
      tester,
      detail: peopleDetail(notes: personNotes(3), notesTruncated: true),
      onEditNote: (note) => edited.add(note.noteId),
    );
    expect(find.textContaining('team table'), findsNothing);
    expect(find.textContaining('Only the newest'), findsNothing);

    await tester.tap(find.text('Show 2 older notes'));
    await tester.pump();
    expect(find.textContaining('team table'), findsOneWidget);
    expect(find.textContaining('her cousin'), findsOneWidget);
    expect(find.text('Only the newest 3 notes are shown.'), findsOneWidget);
    await tester.ensureVisible(_row('edit-note-note-1'));
    await tester.tap(_row('edit-note-note-1'));
    expect(edited, ['note-1']);
  });

  testWidgets('a long message runs the whole row, under its date', (
    tester,
  ) async {
    await _pump(tester, history: personHistory());
    final row = tester.getRect(_row('message-m2'));
    final words = tester.getRect(_in('message-m2', 'by the window'));
    final date = tester.getRect(_in('message-m2', 'Oct'));
    expect(words.top, greaterThanOrEqualTo(date.bottom));
    expect(words.right, greaterThan(date.left));
    expect(words.right, lessThanOrEqualTo(row.right));
  });
}
