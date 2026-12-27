import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/parts/host_event_guest_row.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/parts/host_event_close_out_row.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/events/roster/host_roster_label_filter_bar.dart';
import 'package:catch_host_app/events/widgets/events_programs_section.dart';
import 'package:catch_host_app/programs/planner/parts/program_household_reply_row.dart';
import 'package:catch_host_app/programs/planner/program_body.dart';
import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_operations_notice_list.dart';
import 'package:catch_live/parts/formats_court_row.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_programmes/parts/host_events_function_row.dart';
import 'package:catch_programmes/parts/host_events_program_tile.dart';
import 'package:catch_programmes/parts/staff_dispatch_car_card.dart';
import 'package:catch_programmes/parts/staff_hotel_trip_card.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';
import '../support/contract_preview.dart';
import '../support/widgetbook_harness.dart';

// The host system's renamed program, formats and staff widgets and the
// event rows that moved to the contexts owning their data. Each case shows
// the widget on the system with the boards' wedding and trivia night.

const _programsPath = '[P1 product surfaces]/Host/Programmes';
const _staffPath = '[P1 product surfaces]/Host/Programmes/Staff';
const _eventsPath = '[P1 product surfaces]/Host/Events/Rows';
const _formatsPath = '[P1 product surfaces]/Host/Live/Formats';

final _now = DateTime(2026, 12, 11, 12, 20);

final _program = OrganizerProgramSettings(
  programId: 'aditi-kabir',
  organizerId: 'meher-shah',
  kind: ProgramKind.wedding,
  title: 'Aditi and Kabir’s wedding',
  timezone: 'Asia/Kolkata',
  status: ProgramStatus.active,
  startsAt: DateTime(2026, 12, 12),
  endsAt: DateTime(2026, 12, 14, 23),
  capabilities: const [],
  revision: 4,
);

final _programState = HostProgramState(
  status: HostProgramStatus.ready,
  detail: OrganizerProgramDetail(
    program: _program,
    functions: [
      OrganizerFunctionDetail(
        functionId: 'sangeet',
        name: 'Sangeet',
        startsAt: DateTime(2026, 12, 12, 20),
        endsAt: DateTime(2026, 12, 12, 23),
        venueName: 'Durbar hall, Lakeview Haveli',
        status: ProgramFunctionStatus.scheduled,
        invitationMode: 'allGuests',
        checkInEnabled: true,
        revision: 2,
      ),
    ],
    pickupPoints: const [],
    hotels: const [],
    counts: const {
      'guests': 312,
      'households': 118,
      'inboundLegs': 196,
      'activeStaff': 24,
    },
  ),
);

@widgetbook.UseCase(
  name: 'Players on a court',
  type: FormatsPlayersRow,
  path: _formatsPath,
)
Widget formatsPlayersRowUseCase(BuildContext context) => const CatchStack(
  children: [
    FormatsPlayersRow(players: ['Aanya Rao', 'Kabir Shah']),
    FormatsPlayersRow(
      players: ['Meher', 'Ishaan', 'Zoya', 'Neel', 'Ritu', 'Dev'],
    ),
  ],
);

@widgetbook.UseCase(
  name: 'A car ready to send',
  type: StaffDispatchCarCard,
  path: _staffPath,
)
Widget staffDispatchCarCardUseCase(BuildContext context) => CatchStack(
  children: [
    StaffDispatchCarCard(
      group: TransportGroupSuggestion(
        legIds: const ['mehra', 'kapoor'],
        partyIds: const ['p-mehra', 'p-kapoor'],
        destinationHotelId: 'haveli',
        destinationLabel: 'Lakeview Haveli',
        readiness: TransportGroupReadiness.ready,
        vehicleClassId: 'innova',
        vehicleClassLabel: 'Innova',
        passengers: 6,
        luggageUnits: 6,
        earliestCurbAt: DateTime(2026, 12, 11, 11, 40),
        latestCurbAt: DateTime(2026, 12, 11, 12, 5),
        dispatchBy: DateTime(2026, 12, 11, 12, 30),
        waitOverdue: false,
      ),
      parties: const [
        StaffDispatchParty(
          title: 'The Mehra family, 3 people',
          passengers: 3,
          ready: true,
        ),
        StaffDispatchParty(
          title: 'The Kapoor family, 3 people',
          passengers: 3,
          ready: false,
        ),
      ],
      seats: 6,
      onDispatch: widgetbookNoop,
    ),
  ],
);

@widgetbook.UseCase(
  name: 'A car on the way to the hotel',
  type: StaffHotelTripCard,
  path: _staffPath,
)
Widget staffHotelTripCardUseCase(BuildContext context) => CatchStack(
  children: [
    StaffHotelTripCard(
      trip: ProgramTripSummary(
        tripId: 't1',
        pickupPointId: 'udr',
        destinationHotelId: 'haveli',
        destinationLabel: 'Lakeview Haveli',
        vehicleClassId: 'innova',
        vehicleClassLabel: 'Innova',
        manifestSource: TransportManifestSource.dispatchSnapshot,
        plateDisplay: 'RJ 27 TA 4471',
        vendorId: 'shree',
        vendorName: 'Lantern Lane Travels',
        status: TransportTripStatus.enRoute,
        passengerCount: 3,
        departedAt: DateTime(2026, 12, 11, 12),
        arrivedAt: null,
        estimatedArriveAt: _now.add(const Duration(minutes: 25)),
        voidReason: null,
        guestNames: const ['Neha Mehra', 'Rohan Mehra', 'Ritu Kapoor'],
        revision: 1,
      ),
      now: _now,
      rooms: const {'Neha Mehra': '214'},
      onArrived: widgetbookNoop,
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Reply key',
  type: ProgramReplyKeyRow,
  path: _programsPath,
)
Widget programReplyKeyRowUseCase(BuildContext context) =>
    const CatchStack(children: [ProgramReplyKeyRow()]);

@widgetbook.UseCase(
  name: 'Function names over the grid',
  type: ProgramGridHeader,
  path: _programsPath,
)
Widget programGridHeaderUseCase(BuildContext context) => const CatchStack(
  children: [
    ProgramGridHeader(
      names: ['Mehendi', 'Sangeet', 'Haldi', 'Wedding', 'Reception'],
    ),
  ],
);

@widgetbook.UseCase(
  name: 'The wedding at a glance',
  type: HostProgramSpotlightHeader,
  path: _programsPath,
)
Widget hostProgramSpotlightHeaderUseCase(BuildContext context) =>
    CatchStack(children: [HostProgramSpotlightHeader(state: _programState)]);

@widgetbook.UseCase(
  name: 'People, households and no reply',
  type: HostProgramGuestFilterTabBar,
  path: _programsPath,
)
Widget hostProgramGuestFilterTabBarUseCase(BuildContext context) => CatchStack(
  children: [
    HostProgramGuestFilterTabBar(
      state: _programState,
      layout: HostProgramGuestLayout.people,
      onLayout: (_) {},
      filter: HostProgramGuestFilter.all,
      onFilter: (_) {},
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Loading and error',
  type: HostProgramStateBody,
  path: _programsPath,
)
Widget hostProgramStateBodyUseCase(BuildContext context) => CatchStack(
  children: [
    for (final status in [HostProgramStatus.loading, HostProgramStatus.error])
      WidgetbookViewportFrame.constrainedDevice(
        size: const Size(
          WidgetbookPreviewLayout.phoneChromeWidth,
          WidgetbookPreviewLayout.compactPreviewExtent,
        ),
        child: HostProgramStateBody(status: status, onRetry: widgetbookNoop),
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Saved copy and a failed sync',
  type: StaffOperationsNoticeList,
  path: _staffPath,
)
Widget staffOperationsNoticeListUseCase(BuildContext context) => CatchStack(
  children: [
    StaffOperationsNoticeList(
      outbox: const ProgramOperationOutboxSummary([]),
      savedAt: _now,
      busy: false,
      onSync: widgetbookNoop,
      onReview: widgetbookNoop,
    ),
    StaffOperationsNoticeList(
      outbox: const ProgramOperationOutboxSummary([]),
      errorMessage: 'The last change did not reach the server.',
      busy: false,
      onSync: widgetbookNoop,
      onReview: widgetbookNoop,
    ),
  ],
);

EventAttendee _attendee(String id, String name) => EventAttendee(
  id: id,
  eventId: 'tonight',
  organizerId: 'lantern-lane',
  displayName: name,
  searchName: name.toLowerCase(),
  source: EventAttendeeSource.catchBooking,
  status: EventAttendeeStatus.registered,
  createdAt: DateTime(2026, 10, 27, 19, 30),
  updatedAt: DateTime(2026, 10, 27, 19, 30),
);

@widgetbook.UseCase(
  name: 'Unmarked and marked',
  type: HostEventCloseOutRow,
  path: _eventsPath,
)
Widget hostEventCloseOutRowUseCase(BuildContext context) => CatchStack(
  children: [
    HostEventCloseOutRow(
      attendee: _attendee('a-ishaan', 'Ishaan Bose'),
      came: null,
      onCame: widgetbookNoop,
      onNoShow: widgetbookNoop,
    ),
    HostEventCloseOutRow(
      attendee: _attendee('a-neel', 'Neel Desai'),
      came: false,
      onCame: widgetbookNoop,
      onNoShow: widgetbookNoop,
    ),
  ],
);

@widgetbook.UseCase(
  name: 'With a note and an action',
  type: HostEventGuestRow,
  path: _eventsPath,
)
Widget hostEventGuestRowUseCase(BuildContext context) => CatchStack(
  children: [
    const HostEventGuestRow(name: 'Aanya Sharma', note: 'paid ₹998'),
    HostEventGuestRow(
      name: 'Zoya Merchant',
      note: 'asked to join',
      action: const CatchRowEndAction(
        label: 'Let in',
        onPressed: widgetbookNoop,
      ),
      onTap: widgetbookNoop,
    ),
  ],
);

HostEventRosterInsight _labelled(
  String attendeeId,
  Set<HostRosterInsightSignal> labels, {
  int nights = 5,
}) => HostEventRosterInsight(
  attendeeId: attendeeId,
  contactId: null,
  availability: HostRosterInsightAvailability.ready,
  signals: labels,
  priorAttendedEventCount: nights,
  priorExpectedEventCount: nights,
  priorNoShowCount: 0,
  lastAttendedAt: null,
  attendanceRate: null,
  catchSpend: const [],
);

@widgetbook.UseCase(
  name: 'With labels',
  type: HostEventGuestRow,
  path: _eventsPath,
)
Widget hostEventGuestLabelsUseCase(BuildContext context) => CatchStack(
  children: [
    HostEventGuestRow(
      name: 'Rhea Kapoor',
      insight: _labelled('rhea', {
        HostRosterInsightSignal.member,
        HostRosterInsightSignal.regular,
        HostRosterInsightSignal.reliable,
      }),
    ),
    HostEventGuestRow(
      name: 'Dev Patel',
      insight: _labelled('dev', {HostRosterInsightSignal.firstTime}, nights: 0),
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Regulars on',
  type: HostRosterLabelFilterBar,
  path: _eventsPath,
)
Widget hostRosterLabelFilterBarUseCase(BuildContext context) =>
    HostRosterLabelFilterBar(
      insights: [
        _labelled('rhea', {
          HostRosterInsightSignal.member,
          HostRosterInsightSignal.regular,
        }),
        _labelled('aanya', {HostRosterInsightSignal.regular}),
        _labelled('dev', {HostRosterInsightSignal.firstTime}, nights: 0),
        null,
      ],
      selected: HostRosterInsightFilter.regular,
      onSelected: (_) {},
    );

@widgetbook.UseCase(
  name: 'Two programs in their own colors',
  type: HostEventsProgramTile,
  path: _eventsPath,
)
Widget hostEventsProgramTileUseCase(BuildContext context) => CatchStack(
  children: [
    HostEventsProgramTile(program: _wedding, onTap: widgetbookNoop),
    HostEventsProgramTile(program: _offsite, onTap: widgetbookNoop),
  ],
);

@widgetbook.UseCase(
  name: 'Functions on their own dates',
  type: HostEventsFunctionRow,
  path: _eventsPath,
)
Widget hostEventsFunctionRowUseCase(BuildContext context) =>
    CatchSection.divided(
      first: true,
      children: [
        HostEventsFunctionRow(
          program: _wedding,
          function: _sangeet,
          tonight: true,
          onTap: widgetbookNoop,
        ),
        HostEventsFunctionRow(
          program: _offsite,
          function: _sangeet,
          onTap: widgetbookNoop,
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Programs with New program',
  type: HostEventsProgramsSection,
  path: _eventsPath,
)
Widget hostEventsProgramsSectionUseCase(BuildContext context) =>
    HostEventsProgramsSection(
      programs: [_wedding, _offsite],
      onOpen: (_) {},
      onNew: widgetbookNoop,
    );

final _sangeet = OrganizerFunctionDetail(
  functionId: 'sangeet',
  name: 'Sangeet',
  startsAt: DateTime(2026, 12, 12, 19),
  endsAt: DateTime(2026, 12, 13, 0, 30),
  venueName: 'Lakeview Haveli',
  status: ProgramFunctionStatus.scheduled,
  invitationMode: 'allGuests',
  checkInEnabled: true,
  revision: 1,
);

final _wedding = OrganizerProgramListRow(
  programId: 'aditi-kabir',
  title: 'Aditi and Kabir’s wedding',
  kind: 'wedding',
  status: 'active',
  timezone: 'Asia/Kolkata',
  revision: 4,
  startsAt: DateTime(2026, 12, 12),
  endsAt: DateTime(2026, 12, 14, 23),
  functionCount: 5,
);

final _offsite = OrganizerProgramListRow(
  programId: 'harbor-offsite',
  title: 'Harbor team offsite',
  kind: 'offsite',
  status: 'active',
  timezone: 'Asia/Kolkata',
  revision: 1,
  startsAt: DateTime(2027, 1, 20),
  endsAt: DateTime(2027, 1, 22),
  functionCount: 3,
  brandColor: ProgramBrandColor.mehendi,
);
