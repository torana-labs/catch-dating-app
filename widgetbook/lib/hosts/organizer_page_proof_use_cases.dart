import 'package:catch_host_app/organizer/page_proof_controller.dart';
import 'package:catch_host_app/organizer/page_proof_sheet.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';

const _ways = OrganizerProofOptions(
  catchInstagramHandle: 'outmore.test',
  options: [
    OrganizerProofOption(
      method: OrganizerProofMethod.instagramMessage,
      target: 'lanternlane.social',
    ),
    OrganizerProofOption(
      method: OrganizerProofMethod.lumaDescription,
      target: 'https://luma.com/lantern-lane',
    ),
  ],
);

final _message = OrganizerProofAttempt(
  id: 'instagram',
  method: OrganizerProofMethod.instagramMessage,
  proofText: '482173',
  target: 'lanternlane.social',
  catchInstagramHandle: 'outmore.test',
  expiresAt: DateTime(2026, 12, 22, 10, 30),
);

final _calendar = OrganizerProofAttempt(
  id: 'luma',
  method: OrganizerProofMethod.lumaDescription,
  proofText: 'catch-482173',
  target: 'https://luma.com/lantern-lane',
  catchInstagramHandle: null,
  expiresAt: DateTime(2026, 12, 22, 10, 30),
);

@widgetbook.UseCase(
  name: 'Every step of proving an imported page',
  type: OrganizerPageProofView,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget organizerPageProofPreview(
  BuildContext context,
) => WidgetbookScrollCatalogFrame(
  title: 'Show this page is yours',
  catalogId: 'host.organizer_page_proof',
  children: [
    for (final (label, state) in [
      ('Pick a way', const OrganizerPageProofState(ways: _ways)),
      (
        'Waiting for the message',
        OrganizerPageProofState(ways: _ways, attempt: _message),
      ),
      (
        'Sent from another account',
        OrganizerPageProofState(
          ways: _ways,
          attempt: _message,
          progress: const OrganizerProofProgress(
            OrganizerProofStatus.waiting,
            OrganizerProofRejection.wrongSender,
          ),
        ),
      ),
      (
        'Luma code not found',
        OrganizerPageProofState(
          ways: _ways,
          attempt: _calendar,
          progress: const OrganizerProofProgress(
            OrganizerProofStatus.waiting,
            OrganizerProofRejection.codeNotFound,
          ),
        ),
      ),
      (
        'Code ran out',
        OrganizerPageProofState(
          ways: _ways,
          attempt: _message,
          progress: const OrganizerProofProgress(OrganizerProofStatus.expired),
        ),
      ),
      (
        'No way to check yet',
        const OrganizerPageProofState(
          ways: OrganizerProofOptions(options: [], catchInstagramHandle: null),
        ),
      ),
    ])
      WidgetbookPageStateCard(
        label: label,
        child: WidgetbookContentFrame(
          child: OrganizerPageProofBody(
            state: state,
            onStart: (_) {},
            onCheck: () {},
            onChooseAgain: () {},
            onCopy: (_) {},
            onOpenInstagram: (_) {},
          ),
        ),
      ),
  ],
);
