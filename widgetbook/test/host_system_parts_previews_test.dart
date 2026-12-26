import 'package:catch_audience/parts/host_event_guest_row.dart';
import 'package:catch_bookings/parts/host_event_close_out_row.dart';
import 'package:catch_host_app/events/widgets/events_programs_section.dart';
import 'package:catch_host_app/programs/planner/parts/program_household_reply_row.dart';
import 'package:catch_host_app/programs/planner/program_body.dart';
import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_operations_notice_list.dart';
import 'package:catch_live/parts/formats_court_row.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/parts/host_events_function_row.dart';
import 'package:catch_programmes/parts/host_events_program_tile.dart';
import 'package:catch_programmes/parts/staff_dispatch_car_card.dart';
import 'package:catch_programmes/parts/staff_hotel_trip_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_workspace/hosts/host_system_parts_use_cases.dart';

void main() {
  final cases = <(Type, WidgetBuilder, int)>[
    (FormatsPlayersRow, formatsPlayersRowUseCase, 2),
    (StaffDispatchCarCard, staffDispatchCarCardUseCase, 1),
    (StaffHotelTripCard, staffHotelTripCardUseCase, 1),
    (ProgramReplyKeyRow, programReplyKeyRowUseCase, 1),
    (ProgramGridHeader, programGridHeaderUseCase, 1),
    (HostProgramSpotlightHeader, hostProgramSpotlightHeaderUseCase, 1),
    (HostProgramGuestFilterTabBar, hostProgramGuestFilterTabBarUseCase, 1),
    (HostProgramStateBody, hostProgramStateBodyUseCase, 2),
    (StaffOperationsNoticeList, staffOperationsNoticeListUseCase, 2),
    (HostEventCloseOutRow, hostEventCloseOutRowUseCase, 2),
    (HostEventGuestRow, hostEventGuestRowUseCase, 2),
    (HostEventsProgramTile, hostEventsProgramTileUseCase, 2),
    (HostEventsFunctionRow, hostEventsFunctionRowUseCase, 2),
    (HostEventsProgramsSection, hostEventsProgramsSectionUseCase, 1),
  ];

  for (final (type, builder, count) in cases) {
    testWidgets('$type use case renders in both themes', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1000, 2000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: TickerMode(
                  enabled: false,
                  child: Builder(builder: builder),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(type), findsNWidgets(count));
      }
    });
  }
}
