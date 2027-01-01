import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the event still needs before Publish, each row opening its field.
/// Nothing when it is ready.
class CreateNeedsSection extends StatelessWidget {
  const CreateNeedsSection({
    super.key,
    required this.state,
    required this.onNeed,
    this.title,
  });

  final CreateFlowState state;
  final ValueChanged<CreateProblem> onNeed;

  /// The section's title; null says what is still to set.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final needs = createNeeds(state);
    if (needs.isEmpty) return const SizedBox.shrink();
    return CatchSection(
      key: const ValueKey<String>('create-still-to-set'),
      title: title ?? l10n.hostCreateStillToSet,
      container: CatchSectionVariant.menu,
      footer: state.publishRefused
          ? CatchText(
              l10n.hostCreatePublishRefused,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.danger,
            )
          : null,
      children: [
        for (final need in needs)
          CatchIndexRow(
            key: ValueKey<String>('create-need-${need.name}'),
            title: createNeedLabel(l10n, need),
            titleMaxLines: 2,
            subtitle: switch (need.step) {
              final step? => l10n.hostCreateRailTitle(step: step.name),
              null when need == CreateProblem.organizer =>
                l10n.hostCreateOrganizerHidden,
              null => null,
            },
            onTap: need.step == null || state.working
                ? null
                : () => onNeed(need),
            end: need.step == null
                ? const CatchRowEnd.none()
                : const CatchRowEnd.opens(),
          ),
      ],
    );
  }
}
