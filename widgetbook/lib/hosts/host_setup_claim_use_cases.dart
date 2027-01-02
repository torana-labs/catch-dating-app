import 'package:catch_host_app/onboarding/setup_claim_body.dart';
import 'package:catch_host_app/onboarding/setup_find_body.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_organizers/domain/organizer_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/Onboarding/Is this you?';

const _found = ClaimableOrganizer(
  organizerId: 'lantern-lane',
  sources: [
    ClaimableOrganizerSource.salesCrmVerified,
    ClaimableOrganizerSource.publicPage,
  ],
  prefill: ClaimableOrganizerPrefill(
    name: 'Lantern Lane Social',
    cityName: 'Mumbai',
    categoryLabel: 'Quiz nights',
  ),
  filled: [
    ClaimableOrganizerField.name,
    ClaimableOrganizerField.city,
    ClaimableOrganizerField.organizerType,
  ],
  missing: [
    ClaimableOrganizerField.description,
    ClaimableOrganizerField.photo,
    ClaimableOrganizerField.instagramHandle,
  ],
);

const _pending = ClaimableOrganizer(
  organizerId: 'moonmoth-supper',
  claimPending: true,
  sources: [ClaimableOrganizerSource.selfVerifiedSubmitter],
  prefill: ClaimableOrganizerPrefill(
    name: 'Moonmoth Supper Club',
    cityName: 'Bengaluru',
  ),
);

Widget _phone(Widget body) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(child: CatchScreen(body: body)),
);

@widgetbook.UseCase(
  name: 'Two pages found, one already claimed',
  type: HostSetupFindBody,
  path: _path,
)
Widget hostSetupFoundStates(BuildContext context) => _phone(
  HostSetupFindBody(
    state: HostSetupState(draft: OrganizerDraft(savedAt: DateTime(2026))),
    cities: const [],
    onNameChanged: (_) {},
    onCityChanged: (_) {},
    onAreaChanged: (_) {},
    candidates: const [_found, _pending],
    onClaim: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'Name and role',
  type: HostSetupClaimFormBody,
  path: _path,
)
Widget hostSetupClaimFormStates(BuildContext context) => _phone(
  HostSetupClaimFormBody(
    organizer: _found,
    claimantName: 'Riya Kapoor',
    role: OrganizerClaimRole.founder,
    onNameChanged: (_) {},
    onRoleChanged: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'What the page has and needs',
  type: HostSetupClaimSentBody,
  path: _path,
)
Widget hostSetupClaimSentStates(BuildContext context) =>
    _phone(HostSetupClaimSentBody(organizer: _found, onVerify: () {}));
