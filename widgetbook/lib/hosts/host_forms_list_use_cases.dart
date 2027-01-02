import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/applications_body.dart';
import 'package:catch_host_app/forms/applications_state.dart';
import 'package:catch_host_app/forms/forms_filter_sheet.dart';
import 'package:catch_host_app/people/parts/host_choice_card.dart';
import 'package:catch_host_app/people/people_menu.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_applications_row.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/Forms/List';

final _now = DateTime(2026, 10, 27, 15);

Widget _phone(Widget child) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(register: CatchRegister.quiet, child: child),
);

@widgetbook.UseCase(
  name: 'One question, one tap',
  type: HostChoiceSection,
  path: _path,
)
Widget hostChoiceSection(BuildContext context) => _phone(
  CatchScreen(
    body: CatchPageBody.screen(
      children: [
        HostChoiceSection(
          question: 'What happens after someone answers?',
          children: [
            HostChoiceCard(
              title: 'Application',
              body: 'You decide who gets in, then offer them a place',
              onTap: () {},
            ),
            HostChoiceCard(
              title: 'Interest list',
              body: 'You see who wants to come, and can offer them a place',
              loading: true,
              onTap: () {},
            ),
            const HostChoiceCard(
              title: 'Feedback',
              body: 'Finish an event first',
              onTap: null,
            ),
          ],
        ),
      ],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'A card that can not start',
  type: HostChoiceCard,
  path: _path,
)
Widget hostChoiceCard(BuildContext context) => _phone(
  const CatchScreen(
    body: CatchPageBody.screen(
      children: [
        HostChoiceCard(
          title: 'Feedback',
          body: 'Finish an event first',
          onTap: null,
        ),
      ],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'What a host does to the whole list',
  type: HostPeopleMenu,
  path: '[P1 product surfaces]/Host/People/List',
)
Widget hostPeopleMenu(BuildContext context) => _phone(
  CatchScreen(
    topBar: CatchTopBar(
      title: 'People',
      variant: CatchTopBarVariant.tabHome,
      actions: [HostPeopleMenu(onExport: () {})],
    ),
    body: const CatchPageBody.screen(children: []),
  ),
);

@widgetbook.UseCase(
  name: 'Applications taking answers',
  type: HostFormsFilterSheet,
  path: _path,
)
Widget hostFormsFilterSheet(BuildContext context) => _phone(
  HostFormsFilterSheet(
    purpose: HostFormPurpose.application,
    status: HostFormLifecycleStatus.published,
    onPurpose: (_) {},
    onStatus: (_) {},
    onDone: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Three people waiting',
  type: HostApplicationsRow,
  path: _path,
)
Widget hostApplicationsRow(BuildContext context) => _phone(
  CatchScreen(
    body: CatchPageBody.screen(
      children: [
        CatchSection(
          title: 'Needs you',
          children: [
            HostApplicationsRow(
              items: [
                for (final name in ['Tara Menon', 'Ishaan Bose', 'Nikhil Rao'])
                  _review(name),
              ],
              onOpen: () {},
            ),
          ],
        ),
      ],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Under the form they answered',
  type: HostApplicationsBody,
  path: _path,
)
Widget hostApplicationsBody(BuildContext context) => _phone(
  CatchScreen(
    body: HostApplicationsBody(
      data: CatchData.ready(
        HostApplicationsState.of([
          _entry('Tara Menon', 'Steady pace', const Duration(days: 2)),
          _entry('Ishaan Bose', 'Brisk pace', const Duration(days: 1)),
          _entry('Nikhil Rao', 'Chatty pace', const Duration(hours: 3)),
        ]),
      ),
      now: _now,
      onOpen: (_) {},
      onLoadMore: () {},
    ),
  ),
);

HostAttentionItem _review(String name) => HostAttentionItem(
  id: 'review-$name',
  kind: HostAttentionKind.applicationReview,
  scope: HostAttentionScope.application,
  sourceOwner: HostAttentionSourceOwner.organizerApplications,
  sourceId: name,
  sourceRevision: '1',
  status: HostAttentionStatus.open,
  consequence: HostAttentionConsequence.delaysResponse,
  blocking: false,
  urgency: HostAttentionUrgency.soon,
  destination: const HostAttentionDestination(
    route: HostAttentionDestinationRoute.hostApplications,
  ),
  context: HostAttentionContext(subjectLabel: name),
  dedupeKey: 'applicationReview:$name',
  eventId: null,
  policyVersion: 1,
  resolutionVersion: 1,
  assignedHostUid: null,
  openedAt: _now,
  dueAt: _now,
  expiresAt: _now,
);

HostFormInboxEntry _entry(String name, String answer, Duration age) {
  final submittedAt = _now.subtract(age);
  return HostFormInboxEntry(
    entryId: name,
    submittedAt: submittedAt,
    application: null,
    response: HostFormResponseSummary(
      responseId: name,
      formId: 'sunday-run',
      formTitle: 'Join the Sunday run',
      versionId: 'version-1',
      version: 1,
      status: HostFormResponseStatus.submitted,
      identityKind: HostFormResponseIdentityKind.phoneVerified,
      identity: HostFormResponseIdentity(
        displayName: name,
        email: null,
        phoneE164: null,
        origin: HostFormDataOrigin.respondentGranted,
      ),
      sourceLinkId: null,
      sourceLabel: null,
      submittedAt: submittedAt,
      withdrawnAt: null,
      highlights: [
        HostFormResponseHighlight(
          questionId: 'pace',
          label: 'Pace',
          answer: answer,
        ),
      ],
      conversionKinds: const {},
    ),
  );
}
