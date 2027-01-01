import 'package:catch_host_app/people/add_person_body.dart';
import 'package:catch_host_app/people/add_person_screen.dart';
import 'package:catch_host_app/people/add_person_state.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

// Add person, opened from People: the name, a mobile number or email, and
// an optional private note.

const _path = '[P1 product surfaces]/Host/People';

@widgetbook.UseCase(name: 'Empty form', type: HostAddPersonScreen, path: _path)
Widget hostAddPersonScreenUseCase(BuildContext context) => ProviderScope(
  child: HostAddPersonScreen(
    organizerId: HostOperationsFixtures.primaryOrganizer.id,
  ),
);

@widgetbook.UseCase(
  name: 'No way to reach them',
  type: HostAddPersonBody,
  path: _path,
)
Widget hostAddPersonBodyMissingContactUseCase(BuildContext context) =>
    HostAddPersonBody(
      draft: HostPersonDraft.of(name: 'Maya Kapoor'),
      checked: true,
      onDraft: (_) {},
    );

@widgetbook.UseCase(name: 'Filled in', type: HostAddPersonBody, path: _path)
Widget hostAddPersonBodyFilledUseCase(BuildContext context) =>
    HostAddPersonBody(
      draft: HostPersonDraft.of(
        name: 'Maya Kapoor',
        phone: '+919876543210',
      ).copyWith(note: 'Came with the Thursday run group.'),
      onDraft: (_) {},
    );
