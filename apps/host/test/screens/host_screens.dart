import 'package:catch_host_app/events/event_workspace_screen.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/forms/host_form_workspace_state.dart';
import 'package:catch_host_app/forms/responses_screen.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_test_support/practice_backend/app_screens.dart';

const _organizer = 'organizerId=:organizerId';
const _event = '/host/organizers/:organizerId/events/:eventId';

/// Every ending that shows another screen at the same address. Lists come from
/// the app, so a new view is swept the day it is added.
final hostViews = <String, List<String>>{
  '/host/events': _each(hostEventsRouteView, _organizer),
  '/host/audience': [
    ..._each(hostPeopleRouteView, _organizer),
    for (final view in _each(hostResponsesRouteView))
      '$_organizer&view=responses&$view',
    '$_organizer&view=responses&formId=:formId',
  ],
  '/host/audience/forms/:formId': [
    for (final view in HostFormWorkspaceView.values)
      '$_organizer&view=${view.name}',
  ],
  '/host/organizer': [
    for (final tab in [
      'page',
      'edit',
      'notes',
      'settings',
      'agents',
      'insights',
    ])
      '$_organizer&tab=$tab',
    '$_organizer&tab=agents&agentId=:connectionId',
    '$_organizer&editField=ageRange',
    '$_organizer&editField=name',
  ],
  '/host/programs': ['$_organizer&view=home'],
  '/host/programs/:programId': [
    ..._each(hostProgramRouteView),
    for (final page in HostProgramPage.values) _page(page),
  ],
  '/host/work/:programId/hotel/:hotelId': ['view=departures', 'view=rooms'],
  '$_event/manage': [
    ..._each(hostEventRouteView),
    for (final section in ['guests', 'live', 'report']) 'section=$section',
  ],
  '$_event/success': _each(hostLiveRouteView),
};

String _page(HostProgramPage page) {
  final id = switch (page) {
    HostProgramPage.function => ':functionId',
    HostProgramPage.household => ':householdId',
    HostProgramPage.hotel => ':hotelId',
    HostProgramPage.pickup => ':pickupPointId',
    HostProgramPage.vendor || HostProgramPage.reconcile => ':vendorId',
    HostProgramPage.message => ':programMomentId',
    HostProgramPage.idTracker => ':guestId',
    HostProgramPage.inbox => ':threadId',
    _ => null,
  };
  return id == null ? 'view=${page.name}' : 'view=${page.name}&id=$id';
}

List<String> _each(RouteView<Enum> views, [String? also]) => [
  for (final view in views.values)
    [?also, '${views.key}=${view.name}'].join('&'),
];

void sweepHost(int part) => sweepAppScreens(
  part: part,
  parts: 5,
  role: AppRole.host,
  router: hostGoRouterProvider,
  topology: 'apps/host/test/routing/router_topology_host.json',
  person: 'owner',
  views: hostViews,
);
