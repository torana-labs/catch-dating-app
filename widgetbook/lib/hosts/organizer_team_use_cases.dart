import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/team/access_section.dart';
import 'package:catch_host_app/organizer/team/host_agents_screen.dart';
import 'package:catch_host_app/organizer/team/invite_screen.dart';
import 'package:catch_host_app/organizer/team/permission_copy.dart';
import 'package:catch_host_app/organizer/team/team_host_scope.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/organizers/catalog/fixtures.dart';
import 'package:widgetbook_workspace/support/host_preview.dart';

// What the owner sets for each host: the switches, their agents, and what
// shows when the screen can't open.

const _path = '[P1 product surfaces]/Host/Organizer team';
const _hostUid = 'host-rishi';

@widgetbook.UseCase(
  name: 'Events and page, two on',
  type: OrganizerAccessSection,
  path: _path,
)
Widget organizerAccessSectionUseCase(BuildContext context) => hostPreview(
  OrganizerAccessSection(
    title: context.l10n.hostOrganizerAccessEventsGroup,
    permissions: const [
      OrganizerPermission.events,
      OrganizerPermission.door,
      OrganizerPermission.page,
    ],
    on: const {OrganizerPermission.events, OrganizerPermission.door},
    detailOf: (permission) => permission.switchDetail(context.l10n),
    onChanged: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'What only the owner can do',
  type: OrganizerAccessText,
  path: _path,
)
Widget organizerAccessTextUseCase(BuildContext context) =>
    hostPreview(OrganizerAccessText(context.l10n.hostOrganizerAccessOwnerOnly));

@widgetbook.UseCase(
  name: 'Nothing changed yet',
  type: OrganizerAccessScope,
  path: _path,
)
Widget organizerAccessScopeUseCase(BuildContext context) => hostPreview(
  OrganizerAccessScope(
    unsaved: false,
    child: OrganizerAccessText(context.l10n.hostOrganizerAccessOwnerOnly),
  ),
);

@widgetbook.UseCase(
  name: 'The owner invites someone',
  type: OrganizerTeamOwnerScope,
  path: _path,
)
Widget organizerTeamOwnerScopeUseCase(BuildContext context) => _team(
  uid: 'host-mira',
  child: OrganizerTeamOwnerScope(
    organizerId: widgetbookOrganizerOrganizerId,
    builder: (context, organizer, _) =>
        OrganizerInviteForm(organizer: organizer),
  ),
);

@widgetbook.UseCase(
  name: 'A host opens it',
  type: OrganizerTeamOwnerScope,
  path: _path,
)
Widget organizerTeamOwnerOnlyUseCase(BuildContext context) => _team(
  uid: _hostUid,
  child: OrganizerTeamOwnerScope(
    organizerId: widgetbookOrganizerOrganizerId,
    builder: (context, organizer, _) =>
        OrganizerInviteForm(organizer: organizer),
  ),
);

@widgetbook.UseCase(
  name: 'The host has left the team',
  type: OrganizerTeamHostScope,
  path: _path,
)
Widget organizerTeamHostScopeUseCase(BuildContext context) => _team(
  uid: 'host-mira',
  child: OrganizerTeamHostScope(
    organizerId: widgetbookOrganizerOrganizerId,
    hostId: 'host-who-left',
    builder: (context, organizer, host, access) => OrganizerHostAgentsForm(
      organizer: organizer,
      host: host,
      access: access,
    ),
  ),
);

@widgetbook.UseCase(
  name: 'While the team loads',
  type: OrganizerTeamScaffold,
  path: _path,
)
Widget organizerTeamScaffoldUseCase(BuildContext context) => hostPreview(
  const OrganizerTeamScaffold(
    body: CatchPageBody(child: CatchLoadingIndicator()),
  ),
);

/// The organizer and what its hosts can do, as [uid] reads them.
Widget _team({required String uid, required Widget child}) => ProviderScope(
  overrides: [
    hostOrganizerScopeProvider(
      organizerId: widgetbookOrganizerOrganizerId,
    ).overrideWithValue((
      scope: HostOrganizerScope(
        uid: uid,
        organizers: [widgetbookOrganizerOrganizer],
        organizer: widgetbookOrganizerOrganizer,
      ),
      gap: null,
      error: null,
    )),
    watchOrganizerAccessProvider(
      widgetbookOrganizerOrganizerId,
    ).overrideWithValue(
      const AsyncData(
        OrganizerAccess(
          hosts: {
            _hostUid: ['door'],
          },
        ),
      ),
    ),
  ],
  child: hostPreview(child),
);
