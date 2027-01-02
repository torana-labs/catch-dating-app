import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the plan still lacks before the event can start.
class EventSuccessReadinessField extends StatelessWidget {
  const EventSuccessReadinessField({super.key, required this.issues});

  final List<String> issues;

  @override
  Widget build(BuildContext context) => CatchNotice.inline(
    title: context.l10n.eventSuccessEventSuccessHostSetupTitleBeforeLaunch,
    body: issues.join('\n'),
    tone: CatchNoticeTone.warning,
  );
}
