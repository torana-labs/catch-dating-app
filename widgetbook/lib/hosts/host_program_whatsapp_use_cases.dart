import 'package:catch_host_app/programs/planner/widgets/program_whatsapp_question.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

// What a host is asked once before WhatsApp messages go to guests who have not
// answered.

const _path = '[P1 product surfaces]/Host/Programmes';

Widget _question(
  ProgramKind kind, {
  Future<void> Function(String)? onConfirm,
}) => CatchRoot(
  format: CatchFormat.nightsOut,
  child: CatchPageBody.screen(
    child: HostProgramWhatsappQuestion(
      kind: kind,
      onConfirm: onConfirm ?? (_) async {},
    ),
  ),
);

@widgetbook.UseCase(
  name: 'A wedding',
  type: HostProgramWhatsappQuestion,
  path: _path,
)
Widget hostProgramWhatsappWedding(BuildContext context) =>
    _question(ProgramKind.wedding);

@widgetbook.UseCase(
  name: 'A company event',
  type: HostProgramWhatsappQuestion,
  path: _path,
)
Widget hostProgramWhatsappCompany(BuildContext context) =>
    _question(ProgramKind.corporate);

@widgetbook.UseCase(
  name: 'An answer that is not saved',
  type: HostProgramWhatsappQuestion,
  path: _path,
)
Widget hostProgramWhatsappFailure(BuildContext context) => _question(
  ProgramKind.wedding,
  onConfirm: (_) async => throw StateError('No answer'),
);
