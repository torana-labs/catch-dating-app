import 'package:catch_host_app/organizer/page_proof_controller.dart';
import 'package:catch_host_app/organizer/page_proof_sheet.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';

const _ways = OrganizerProofOptions(
  catchInstagramHandle: 'catch.demo',
  options: [
    OrganizerProofOption(
      method: OrganizerProofMethod.instagramMessage,
      target: 'lanternlanesocial',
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
  target: 'lanternlanesocial',
  catchInstagramHandle: 'catch.demo',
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

final _steps = <String, OrganizerPageProofState>{
  'Pick a way': const OrganizerPageProofState(ways: _ways),
  'Waiting for the message': OrganizerPageProofState(
    ways: _ways,
    attempt: _message,
  ),
  'Sent from another account': OrganizerPageProofState(
    ways: _ways,
    attempt: _message,
    progress: const OrganizerProofProgress(
      OrganizerProofStatus.waiting,
      OrganizerProofRejection.wrongSender,
    ),
  ),
  'Luma code not found': OrganizerPageProofState(
    ways: _ways,
    attempt: _calendar,
    progress: const OrganizerProofProgress(
      OrganizerProofStatus.waiting,
      OrganizerProofRejection.codeNotFound,
    ),
  ),
  'Code ran out': OrganizerPageProofState(
    ways: _ways,
    attempt: _message,
    progress: const OrganizerProofProgress(OrganizerProofStatus.expired),
  ),
  'No way to check yet': const OrganizerPageProofState(
    ways: OrganizerProofOptions(options: [], catchInstagramHandle: null),
  ),
};

@widgetbook.UseCase(
  name: 'Every step of proving an imported page',
  type: OrganizerPageProofSheet,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget organizerPageProofSheetPreview(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'Show this page is yours',
      catalogId: 'host.organizer_page_proof',
      children: [
        for (final MapEntry(:key, :value) in _steps.entries)
          WidgetbookPageStateCard(
            label: key,
            child: WidgetbookContentFrame(
              child: ProviderScope(
                overrides: [
                  organizerPageProofControllerProvider.overrideWith2(
                    (_) => _AtStep(value),
                  ),
                ],
                child: const OrganizerPageProofSheet(
                  organizerId: 'lantern-lane',
                ),
              ),
            ),
          ),
      ],
    );

/// Holds the sheet at one step; its buttons do nothing.
class _AtStep extends OrganizerPageProofController {
  _AtStep(this._step);

  final OrganizerPageProofState _step;

  @override
  Future<OrganizerPageProofState> build(String organizerId) async => _step;

  @override
  Future<void> start(OrganizerProofMethod method) async {}

  @override
  Future<OrganizerPageProofState?> check() async => null;

  @override
  void chooseAgain() {}
}
