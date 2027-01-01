// The sheets guests come in with from outside: one guest by hand, a
// spreadsheet read and checked, and a forwarded file; then a step of the plan
// and the place picker. Everybody here is made up.

import 'package:catch_audience/data/host_roster_intake_repository.dart';
import 'package:catch_audience/domain/guest_list_import_preview.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/events/location_picker_screen.dart';
import 'package:catch_host_app/events/roster/host_guest_list_columns_sheet.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_section.dart';
import 'package:catch_host_app/events/roster/host_roster_intake_review_sheet.dart';
import 'package:catch_host_app/events/widgets/event_plan_step_sheet.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';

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

final hostGuestListSheetCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_guest_add_failed',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => const HostManualAttendeeSheet(
      typed: EventAttendeeImportRow(
        rowId: 'manual',
        displayName: 'Asha Shah',
        phone: '+9112',
        partySize: 2,
        status: EventAttendeeStatus.registered,
      ),
      problem: 'invalid-phone',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_guest_list_columns',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => HostGuestListColumnsSheet(
      initial: GuestListImportPreview.fromCallableData({
        'status': 'previewed',
        'summary': {
          'headline': 'This adds 2 guests and updates 0 guests.',
          'lines': ['Read as a guest list (columns matched by name).'],
        },
        'result': {
          'headers': ['Guest', 'Email', 'Ticket'],
          'columnShapes': ['text', 'email-like', 'text'],
          'mapping': {'displayName': 0, 'email': 1, 'ticketType': 2},
          'needsMapping': false,
          'sessionId': 'hri_sample',
          'counts': {'add': 2, 'needsReview': 1},
          'rows': [
            {'displayName': 'Asha Shah'},
            {'displayName': 'Ravi Rao'},
          ],
          'truncatedCount': 0,
        },
      }),
      repreview: (_, _) => throw UnimplementedError(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_guest_list_check',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => HostRosterIntakeReviewSheet(
      review: _intakeReview,
      scopeRevision: ValueNotifier<int>(0),
      onSetExcluded: (review, _) async => review,
      onApply: (review) async => review,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_guest_list_forward',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => HostRosterHandoffSheet(
      instructions: EventRosterHandoffInstructions(
        eventId: 'sample-event',
        expiresAt: DateTime(2026, 7, 15, 20),
        emailStatus: EventRosterHandoffChannelStatus.available,
        emailAlias: 'guests-4821@example.test',
        whatsappStatus: EventRosterHandoffChannelStatus.available,
        whatsappNumber: '+91 90000 00000',
        whatsappMessage: 'LIST 4821',
      ),
      onCopy: (_) async {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan_step',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => HostEventPlanStepSheet(
      step: const EventSuccessPlanStep(
        stepId: 'welcome',
        title: 'Welcome and first round',
        durationMinutes: 20,
        hostInstruction: 'Say where the water is.',
      ),
      isNew: false,
      onSave: (_) {},
      onRemove: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_place_picker_chosen',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => const LocationPickerScreen(
      initialLocation: LocationCoordinate(19.076, 72.8777),
      initialLabel: 'Harbour Steps',
      usePlatformMapView: false,
      loadMapTiles: false,
    ),
  ),
];
