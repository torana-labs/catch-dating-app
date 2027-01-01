import 'package:catch_audience/data/host_roster_intake_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/events/roster/host_guest_list_saved_sheet.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart';
import 'package:catch_host_app/events/roster/host_roster_intake_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget sheet) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: sheet),
  ),
);

HostRosterIntakeFieldChange _change(
  String field,
  String? before,
  String? after, [
  String origin = 'upload',
]) => HostRosterIntakeFieldChange(
  field: field,
  currentValue: before,
  proposedValue: after,
  origin: origin,
);

void main() {
  testWidgets('the check says values as a person reads them', (tester) async {
    final revision = ValueNotifier(0);
    addTearDown(revision.dispose);
    await _pump(
      tester,
      HostRosterIntakeReviewSheet(
        review: HostRosterIntakeReview(
          sessionId: 'hri_1',
          revision: 1,
          fileName: 'guests.csv',
          state: 'review',
          reviewHash: 'a',
          previewHash: 'b',
          idempotencyKey: 'c',
          eligibleForApply: true,
          counts: const {'update': 1, 'add': 0, 'needsReview': 0},
          rows: [
            HostRosterIntakePreviewRow(
              rowId: '2',
              sourceRowNumber: 2,
              displayName: 'Asha Shah',
              kind: 'update',
              changedFields: const [],
              fieldChanges: [
                _change('status', 'registered', 'cancelled'),
                _change('revenueAmountMinor', null, '150000', 'hostCorrection'),
                _change('revenueCurrency', null, 'INR', 'hostCorrection'),
                _change('revenueSource', null, 'hostEstimate'),
                _change('ticketType', 'VIP', null),
              ],
              issueCode: null,
            ),
          ],
          excludedRowIds: const [],
        ),
        scopeRevision: revision,
        onSetExcluded: (review, _) async => review,
        onApply: (review) async => review,
      ),
    );
    expect(
      find.textContaining('Booking status: Canceled, was Booked'),
      findsOneWidget,
    );
    expect(
      find.textContaining('₹1,500 · changed or estimated by you'),
      findsOneWidget,
    );
    expect(find.textContaining('your estimate'), findsOneWidget);
    expect(find.textContaining('removed, was VIP'), findsOneWidget);
    expect(find.textContaining('150000'), findsNothing);
    expect(find.textContaining('INR'), findsNothing);
    // Only what there is gets a badge.
    expect(find.text('Changed: 1'), findsOneWidget);
    expect(find.textContaining(': 0'), findsNothing);
  });

  testWidgets('a figure without its currency takes no symbol', (tester) async {
    final revision = ValueNotifier(0);
    addTearDown(revision.dispose);
    await _pump(
      tester,
      HostRosterIntakeReviewSheet(
        review: HostRosterIntakeReview(
          sessionId: 'hri_1',
          revision: 1,
          fileName: 'guests.csv',
          state: 'review',
          reviewHash: 'a',
          previewHash: 'b',
          idempotencyKey: 'c',
          eligibleForApply: true,
          counts: const {'update': 1},
          rows: [
            HostRosterIntakePreviewRow(
              rowId: '2',
              sourceRowNumber: 2,
              displayName: 'Asha Shah',
              kind: 'update',
              changedFields: const [],
              fieldChanges: [_change('revenueAmountMinor', '100000', '150000')],
              issueCode: null,
            ),
          ],
          excludedRowIds: const [],
        ),
        scopeRevision: revision,
        onSetExcluded: (review, _) async => review,
        onApply: (review) async => review,
      ),
    );
    expect(find.textContaining('₹'), findsNothing);
    expect(find.textContaining('1500, was 1000'), findsOneWidget);
  });

  testWidgets('a guest who could not be added keeps what was typed', (
    tester,
  ) async {
    await _pump(
      tester,
      const HostManualAttendeeSheet(
        typed: EventAttendeeImportRow(
          rowId: 'manual',
          displayName: 'Asha Shah',
          phone: '12',
          partySize: 2,
          status: EventAttendeeStatus.registered,
        ),
        problem: 'invalid-phone',
      ),
    );
    expect(find.text('Asha Shah'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(
      find.text('We can’t use this phone number. Check it, or leave it empty.'),
      findsOneWidget,
    );
  });

  testWidgets('a number pasted under the wrong country is not saved', (
    tester,
  ) async {
    await _pump(tester, const HostManualAttendeeSheet());
    await tester.enterText(
      find.descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is CatchTextField && widget.label == 'Guest name',
        ),
        matching: find.byType(TextField),
      ),
      'Asha Shah',
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(CatchPhoneField),
        matching: find.byType(TextField),
      ),
      '+44 7700 900123',
    );
    await tester.tap(find.text('Add to guest list'));
    await tester.pump();
    expect(find.byType(HostManualAttendeeSheet), findsOneWidget);
    expect(
      find.text('We can’t use this phone number. Check it, or leave it empty.'),
      findsOneWidget,
    );
  });

  testWidgets('a saved list says what happened, without codes', (tester) async {
    await _pump(
      tester,
      const HostGuestListSavedSheet(
        fileName: 'guests.csv',
        added: 12,
        changed: 0,
        leftOut: 1,
      ),
    );
    expect(find.text('12 guests added, no one changed.'), findsOneWidget);
    expect(find.textContaining('1 guest was left out.'), findsOneWidget);
  });
}
