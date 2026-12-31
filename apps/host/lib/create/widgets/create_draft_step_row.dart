import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One create step of a draft the host came back to: a tick once it is done,
/// what it holds in a line, and the way in.
class CreateDraftStepRow extends StatelessWidget {
  const CreateDraftStepRow({
    super.key,
    required this.step,
    required this.subtitle,
    required this.onTap,
    required this.done,
  });

  final CreateStep step;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool done;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    key: ValueKey<String>('create-left-${step.name}'),
    icon: done ? CatchIcons.check : CatchIcons.add,
    iconTone: done ? CatchIndexRowTone.success : CatchIndexRowTone.neutral,
    title: context.l10n.hostCreateRailTitle(step: step.name),
    subtitle: subtitle,
    onTap: onTap,
    end: const CatchRowEnd.opens(),
  );
}
