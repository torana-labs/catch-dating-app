import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/create_preview.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_host_app/create/create_tickets_body.dart'
    show createDefaultPlaces;
import 'package:catch_host_app/create/widgets/create_needs_section.dart';
import 'package:catch_host_app/create/widgets/create_photos_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A draft the host came back to: what it is so far, what is left with each
/// row opening its field, what is done, and the plan while it is empty.
class CreateWhatsLeftBody extends StatelessWidget {
  const CreateWhatsLeftBody({
    super.key,
    required this.state,
    required this.onStep,
    required this.onNeed,
    this.onRetryPhotos,
    this.onDelete,
  });

  final CreateFlowState state;
  final ValueChanged<CreateStep> onStep;
  final ValueChanged<CreateProblem> onNeed;
  final VoidCallback? onRetryPhotos;

  /// Null for a draft the team can open too, which this phone cannot delete.
  final VoidCallback? onDelete;

  static const _steps = [
    CreateStep.basics,
    CreateStep.when,
    CreateStep.tickets,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preview = CreatePreview.of(context, state);
    final needs = createNeeds(state);
    final waiting = {for (final need in needs) ?need.step};
    final planned = state.plan.isNotEmpty;
    final done = [
      for (final step in _steps)
        if (!waiting.contains(step)) step,
      if (planned) CreateStep.plan,
    ];
    final name = (state.draft.name ?? '').trim();
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              name.isEmpty ? l10n.hostCreateUntitled : name,
              variant: CatchTextVariant.displaySection,
            ),
            CatchText(
              '${preview.when} · ${preview.placeName}',
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (state.changedSince)
          CatchNotice.inline(
            key: const ValueKey<String>('create-changed-since'),
            tone: CatchNoticeTone.warning,
            body: l10n.hostCreateChangedSince,
          ),
        if (CreatePhotosRetryRow.isNeeded(state))
          CreatePhotosRetryRow(state: state, onRetry: onRetryPhotos),
        CreateNeedsSection(
          state: state,
          onNeed: onNeed,
          title: l10n.hostCreateThingsLeft(count: needs.length),
        ),
        if (done.isNotEmpty)
          CatchSection(
            key: const ValueKey<String>('create-done'),
            title: l10n.hostCreateDraftDone,
            container: CatchSectionVariant.menu,
            children: [
              for (final step in done)
                _StepRow(
                  step: step,
                  subtitle: _summary(context, preview, step),
                  onTap: state.working ? null : () => onStep(step),
                  done: true,
                ),
            ],
          ),
        if (!planned)
          CatchSection(
            key: const ValueKey<String>('create-optional'),
            title: l10n.hostCreateDraftOptional,
            container: CatchSectionVariant.menu,
            children: [
              _StepRow(
                step: CreateStep.plan,
                subtitle: l10n.hostCreateDraftPlanNote,
                onTap: state.working ? null : () => onStep(CreateStep.plan),
                done: false,
              ),
            ],
          ),
        if (onDelete case final onDelete?)
          CatchButton.text(
            key: const ValueKey<String>('create-delete-draft'),
            label: l10n.hostCreateDeleteDraft,
            tone: CatchButtonTone.danger,
            onPressed: state.working ? null : onDelete,
          ),
      ],
    );
  }

  /// What [step] holds, in a line.
  String? _summary(
    BuildContext context,
    CreatePreview preview,
    CreateStep step,
  ) {
    final l10n = context.l10n;
    final draft = state.draft;
    return switch (step) {
      CreateStep.basics => preview.formatLabel,
      CreateStep.when => '${preview.when} · ${preview.placeName}',
      CreateStep.tickets when draft.externalBookingMode =>
        l10n.hostCreateSellElsewhere,
      CreateStep.tickets => _tickets(l10n),
      CreateStep.plan => l10n.hostCreateDraftPlanParts(
        count: state.plan.length,
      ),
      CreateStep.share => null,
    };
  }

  String? _tickets(AppLocalizations l10n) {
    final currency = createCurrencyOf(state);
    final minor = createPriceMinor(state.draft.price, currencyCode: currency);
    if (minor == null) return null;
    return l10n.hostCreateDraftTickets(
      price: minor == 0
          ? l10n.hostCreateDraftFree
          : EventFormatters.priceInPaise(minor, currencyCode: currency),
      count: int.tryParse(state.draft.capacity ?? '') ?? createDefaultPlaces,
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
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
