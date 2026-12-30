import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_screen.dart';
import 'package:catch_host_app/programs/planner/inbox/program_inbox_screen.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_screen.dart';
import 'package:catch_host_app/programs/planner/program_alert_screen.dart';
import 'package:catch_host_app/programs/planner/program_branding_screen.dart';
import 'package:catch_host_app/programs/planner/program_details_screen.dart';
import 'package:catch_host_app/programs/planner/program_function_screen.dart';
import 'package:catch_host_app/programs/planner/program_household_screen.dart';
import 'package:catch_host_app/programs/planner/program_id_tracker_screen.dart';
import 'package:catch_host_app/programs/planner/program_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_live_board_screen.dart';
import 'package:catch_host_app/programs/planner/program_message_screen.dart';
import 'package:catch_host_app/programs/planner/program_messages_screen.dart';
import 'package:catch_host_app/programs/planner/program_photos_screen.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_screen.dart';
import 'package:catch_host_app/programs/planner/program_screen.dart';
import 'package:catch_host_app/programs/planner/program_setup_screen.dart';
import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/program_share_screen.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// The program's views, switched in place on the workspace route as its
/// `view` query: Schedule (no query), Guests, Travel and Team.
enum HostProgramView { schedule, guests, travel, team }

/// The planner pages that ride on the program workspace route as a
/// `view` query, so they need no route of their own. Each is pushed over
/// the program; the views above are not pages.
enum HostProgramPage {
  function,
  household,
  hotel,
  pickup,
  vendor,
  messages,
  message,
  alert,
  liveBoard,
  branding,
  idTracker,
  reconcile,
  photos,
  inbox,
  assistant,
  lodging,
  details,
  counts,
}

/// The workspace route's screen for [uri]: the program on the view its
/// `view` query names, or the page it names. `filter=noReply` opens Guests on
/// the households still to reply.
Widget hostProgramScreenForUri(String programId, Uri uri) {
  final query = uri.queryParameters;
  final id = query['id'];
  final page = HostProgramPage.values
      .where((page) => page.name == query['view'])
      .firstOrNull;
  return switch (page) {
    HostProgramPage.function when id != null => HostProgramFunctionScreen(
      programId: programId,
      functionId: id,
    ),
    HostProgramPage.household when id != null => HostProgramHouseholdScreen(
      programId: programId,
      householdId: id,
    ),
    HostProgramPage.hotel => HostProgramSetupScreen(
      programId: programId,
      kind: HostProgramSetupKind.hotel,
      id: id,
    ),
    HostProgramPage.pickup => HostProgramSetupScreen(
      programId: programId,
      kind: HostProgramSetupKind.pickup,
      id: id,
    ),
    HostProgramPage.vendor => HostProgramSetupScreen(
      programId: programId,
      kind: HostProgramSetupKind.vendor,
      id: id,
    ),
    HostProgramPage.messages => HostProgramMessagesScreen(programId: programId),
    HostProgramPage.message => HostProgramMessageScreen(
      programId: programId,
      momentId: id,
      functionId: query['function'],
      template: ProgramMessageTemplate.fromKey(query['template']),
    ),
    HostProgramPage.alert => HostProgramAlertScreen(
      programId: programId,
      momentId: id,
    ),
    HostProgramPage.liveBoard => HostProgramLiveBoardScreen(
      programId: programId,
    ),
    HostProgramPage.branding => HostProgramBrandingScreen(programId: programId),
    HostProgramPage.reconcile when id != null => HostProgramReconcileScreen(
      programId: programId,
      vendorId: id,
    ),
    HostProgramPage.photos => HostProgramPhotosScreen(programId: programId),
    HostProgramPage.idTracker => HostProgramIdTrackerScreen(
      programId: programId,
      initialGuestId: id,
    ),
    HostProgramPage.inbox => HostProgramInboxScreen(
      programId: programId,
      initialThreadId: id,
    ),
    HostProgramPage.assistant => HostProgramAssistantScreen(
      programId: programId,
    ),
    HostProgramPage.lodging => HostProgramLodgingScreen(programId: programId),
    HostProgramPage.details => HostProgramDetailsScreen(programId: programId),
    HostProgramPage.counts => HostProgramShareScreen(programId: programId),
    _ => HostProgramScreen(
      programId: programId,
      view:
          HostProgramView.values
              .where((view) => view.name == query['view'])
              .firstOrNull ??
          HostProgramView.schedule,
      filter:
          HostProgramGuestFilter.values
              .where((filter) => filter.name == query['filter'])
              .firstOrNull ??
          HostProgramGuestFilter.all,
    ),
  };
}

/// Pushes a planner page over the current one.
void openHostProgramPage(
  BuildContext context,
  String programId,
  HostProgramPage page, {
  String? id,
  Map<String, String> query = const {},
}) => context.pushNamed(
  Routes.hostProgramWorkspaceScreen.name,
  pathParameters: {'programId': programId},
  queryParameters: {...query, 'view': page.name, 'id': ?id},
);

/// Opens the page for adding guests; [file] goes straight to picking one.
void openHostProgramImport(
  BuildContext context,
  String programId, {
  bool file = false,
}) => context.pushNamed(
  Routes.hostProgramImportScreen.name,
  pathParameters: {'programId': programId},
  queryParameters: {if (file) hostProgramImportFrom: hostProgramImportFile},
);

/// Opens the program on [view], over the current page.
void openHostProgramView(
  BuildContext context,
  String programId,
  HostProgramView view,
) => context.pushNamed(
  Routes.hostProgramWorkspaceScreen.name,
  pathParameters: {'programId': programId},
  queryParameters: {'view': view.name},
);

/// Leaves a planner page for the program behind it, or opens the program on
/// [view] when the page was opened by its link.
void leaveHostProgramPage(
  BuildContext context,
  String programId,
  HostProgramView view,
) => context.canPop()
    ? context.pop()
    : context.goNamed(
        Routes.hostProgramWorkspaceScreen.name,
        pathParameters: {'programId': programId},
        queryParameters: {'view': view.name},
      );

/// Where the program workspace keeps its view: `view`, Schedule when the
/// link names none. A switch drops the rest of the link, such as a Guests
/// filter, unless the switch sets it again.
const hostProgramRouteView = RouteView<HostProgramView>(
  key: 'view',
  values: HostProgramView.values,
  home: HostProgramView.schedule,
  keeps: {},
);

/// The old Guests and Team routes land on their view of the workspace,
/// keeping their query (`filter=noReply`).
String hostProgramViewRedirect(GoRouterState state, HostProgramView view) =>
    state.namedLocation(
      Routes.hostProgramWorkspaceScreen.name,
      pathParameters: {'programId': state.pathParameters['programId']!},
      queryParameters: {...state.uri.queryParameters, 'view': view.name},
    );
