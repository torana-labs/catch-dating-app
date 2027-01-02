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
      gap: CatchStackGap.section,
      children: [
        CatchStack(
          children: [
            CatchText(
              name.isEmpty ? l10n.hostCreateUntitled : name,
              variant: CatchTextVariant.displaySection,
            ),
            // Once both are set, the step's own row says them.
            if (waiting.contains(CreateStep.when))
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
            title: l10n.sharedStatusDone,
            children: [
              for (final step in done)
                CatchTaskRow(
                  key: ValueKey<String>('create-left-${step.name}'),
                  tone: CatchIndexRowTone.success,
                  title: l10n.hostCreateRailTitle(step: step.name),
                  support: _summary(context, preview, step),
                  onTap: () => onStep(step),
                ),
            ],
          ),
        if (!planned)
          CatchSection(
            key: const ValueKey<String>('create-optional'),
            title: l10n.hostCreateDraftOptional,
            children: [
              CatchLinkRow(
                key: const ValueKey<String>('create-left-plan'),
                title: l10n.hostCreateRailTitle(step: CreateStep.plan.name),
                support: l10n.hostCreateDraftPlanNote,
                onTap: () => onStep(CreateStep.plan),
              ),
            ],
          ),
        if (onDelete case final onDelete?)
          CatchSection(
            children: [
              CatchLinkRow(
                key: const ValueKey<String>('create-delete-draft'),
                title: l10n.hostCreateDeleteDraft,
                destructive: true,
                onTap: onDelete,
              ),
            ],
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
