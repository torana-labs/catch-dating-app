import 'package:catch_audience/data/host_roster_intake_repository.dart';
import 'package:catch_audience/domain/guest_list_import_preview.dart';
import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_host_app/events/roster/host_guest_list_columns_sheet.dart';
import 'package:catch_host_app/events/roster/host_guest_list_saved_sheet.dart';
import 'package:catch_host_app/events/roster/host_roster_intake_review_sheet.dart';
import 'package:catch_host_app/events/roster/host_roster_mapping_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

import '../preview_layout_contracts.dart';

const _headers = ['Guest', 'Email', 'Ticket'];

@widgetbook.UseCase(
  name: 'Adds, updates, and identity conflicts',
  type: HostRosterIntakeReviewSheet,
  path: '[P1 product surfaces]/Host/Roster',
)
Widget hostRosterIntakeReviewSheetStates(BuildContext context) =>
    const WidgetbookScrollCatalogFrame(
      title: 'HostRosterIntakeReviewSheet',
      catalogId: 'host.roster_intake_review',
      children: [
        WidgetbookPageStateCard(
          label: 'Review required before apply',
          child: WidgetbookViewportFrame.sheet(
            size: Size(
              WidgetbookPreviewLayout.phoneChromeWidth,
              WidgetbookPreviewLayout.phoneSheetHeight,
            ),
            child: _HostRosterIntakeReviewPreview(),
          ),
        ),
      ],
    );

class _HostRosterIntakeReviewPreview extends StatefulWidget {
  const _HostRosterIntakeReviewPreview();

  @override
  State<_HostRosterIntakeReviewPreview> createState() =>
      _HostRosterIntakeReviewPreviewState();
}

class _HostRosterIntakeReviewPreviewState
    extends State<_HostRosterIntakeReviewPreview> {
  final _scopeRevision = ValueNotifier<int>(0);

  @override
  void dispose() {
    _scopeRevision.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HostRosterIntakeReviewSheet(
    review: _intakeReview,
    scopeRevision: _scopeRevision,
    onSetExcluded: (review, _) async => review,
    onApply: (review) async => review,
  );
}

const _intakeReview = HostRosterIntakeReview(
  sessionId: 'hri_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  revision: 3,
  fileName: 'eventbrite-guests.xlsx',
  state: 'review',
  reviewHash:
      'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
  previewHash:
      'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
  idempotencyKey: 'guestimport-preview',
  eligibleForApply: false,
  counts: {
    'add': 1,
    'update': 1,
    'unchanged': 0,
    'excluded': 1,
    'needsReview': 0,
    'identityConflict': 1,
  },
  rows: [
    HostRosterIntakePreviewRow(
      rowId: '2',
      sourceRowNumber: 2,
      displayName: 'Asha Shah',
      externalReference: 'ticket-2',
      kind: 'add',
      changedFields: ['displayName', 'ticketType'],
      fieldChanges: [
        HostRosterIntakeFieldChange(
          field: 'displayName',
          currentValue: null,
          proposedValue: 'Asha Shah',
          origin: 'upload',
        ),
        HostRosterIntakeFieldChange(
          field: 'ticketType',
          currentValue: null,
          proposedValue: 'General admission',
          origin: 'upload',
        ),
      ],
      issueCode: null,
    ),
    HostRosterIntakePreviewRow(
      rowId: '3',
      sourceRowNumber: 3,
      displayName: 'Ravi Rao',
      externalReference: 'ticket-3',
      kind: 'update',
      changedFields: ['ticketType'],
      fieldChanges: [
        HostRosterIntakeFieldChange(
          field: 'ticketType',
          currentValue: 'General admission',
          proposedValue: 'VIP',
          origin: 'hostCorrection',
        ),
      ],
      issueCode: null,
    ),
    HostRosterIntakePreviewRow(
      rowId: '4',
      sourceRowNumber: 4,
      displayName: 'Maya Iyer',
      externalReference: 'ticket-4',
      kind: 'identityConflict',
      changedFields: ['phone'],
      fieldChanges: [
        HostRosterIntakeFieldChange(
          field: 'phone',
          currentValue: null,
          proposedValue: '+919876543210',
          origin: 'upload',
        ),
        HostRosterIntakeFieldChange(
          field: 'revenueAmountMinor',
          currentValue: null,
          proposedValue: '150000',
          origin: 'hostCorrection',
        ),
        HostRosterIntakeFieldChange(
          field: 'revenueCurrency',
          currentValue: null,
          proposedValue: 'INR',
          origin: 'hostCorrection',
        ),
      ],
      issueCode: 'contact-belongs-to-another-attendee',
    ),
    HostRosterIntakePreviewRow(
      rowId: '5',
      sourceRowNumber: 5,
      displayName: 'Cancelled guest',
      externalReference: 'ticket-5',
      kind: 'excluded',
      changedFields: [],
      issueCode: null,
    ),
  ],
  excludedRowIds: ['5'],
);

@widgetbook.UseCase(
  name: 'Mapped and excluded columns',
  type: HostRosterMappingField,
  path: '[P1 product surfaces]/Host/Roster',
)
Widget hostRosterMappingFieldStates(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'HostRosterMappingField',
      catalogId: 'host.roster_mapping',
      children: [
        for (final mapped in [true, false])
          WidgetbookPageStateCard(
            label: mapped ? 'Guest samples' : 'Column excluded',
            child: WidgetbookContentFrame(
              child: HostRosterMappingField(
                field: HostRosterField.displayName,
                headers: _headers,
                columnHints: const [
                  'Text',
                  'Looks like email addresses',
                  'Text',
                ],
                value: mapped ? 0 : null,
                onChanged: (_) {},
              ),
            ),
          ),
      ],
    );

GuestListImportPreview _guestListPreview({required bool needsMapping}) =>
    GuestListImportPreview.fromCallableData({
      'status': needsMapping ? 'needs_input' : 'previewed',
      'summary': {
        'headline': needsMapping
            ? "We couldn't read this file's columns."
            : 'This adds 2 guests and updates 0 guests.',
        'lines': ['Read as a guest list (columns matched by name).'],
      },
      'result': {
        'headers': _headers,
        'columnShapes': ['text', 'email-like', 'text'],
        'mapping': {
          'displayName': needsMapping ? null : 0,
          'email': 1,
          'ticketType': 2,
        },
        'needsMapping': needsMapping,
        'sessionId': needsMapping ? null : 'hri_${'a' * 48}',
        'counts': {'add': needsMapping ? 0 : 2},
        'rows': [
          if (!needsMapping) ...[
            {'displayName': 'Asha Shah'},
            {'displayName': 'Ravi Rao'},
          ],
        ],
        'truncatedCount': 0,
      },
    });

@widgetbook.UseCase(
  name: 'Read on the server, ready and missing name column',
  type: HostGuestListColumnsSheet,
  path: '[P1 product surfaces]/Host/Roster',
)
Widget hostGuestListColumnsSheetStates(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'HostGuestListColumnsSheet',
      catalogId: 'host.guest_list_columns',
      children: [
        for (final needsMapping in [false, true])
          WidgetbookPageStateCard(
            label: needsMapping ? 'Guest name column required' : 'Ready',
            child: WidgetbookViewportFrame.sheet(
              size: const Size(
                WidgetbookPreviewLayout.phoneChromeWidth,
                WidgetbookPreviewLayout.phoneSheetHeight,
              ),
              child: HostGuestListColumnsSheet(
                initial: _guestListPreview(needsMapping: needsMapping),
                repreview: (_, _) async =>
                    _guestListPreview(needsMapping: false),
                suggestedRevenueAmountMinor: 150000,
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Saved, with and without guests left out',
  type: HostGuestListSavedSheet,
  path: '[P1 product surfaces]/Host/Roster',
)
Widget hostGuestListSavedSheetStates(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'HostGuestListSavedSheet',
      catalogId: 'host.guest_list_saved',
      children: [
        for (final leftOut in [0, 2])
          WidgetbookPageStateCard(
            label: leftOut == 0 ? 'Everyone is in' : 'Two left out',
            child: WidgetbookViewportFrame.sheet(
              size: const Size(
                WidgetbookPreviewLayout.phoneChromeWidth,
                WidgetbookPreviewLayout.phoneSheetHeight,
              ),
              child: HostGuestListSavedSheet(
                fileName: 'guests.xlsx',
                added: 12,
                changed: 1,
                leftOut: leftOut,
              ),
            ),
          ),
      ],
    );
