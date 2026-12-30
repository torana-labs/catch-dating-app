import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shared room-layout setup used by Create Event and post-creation Host Setup.
///
/// Persistence remains owned by the caller so the component can be rendered in
/// fixtures and tests without providers.
class EventSuccessRoomSetupSection extends ConsumerWidget {
  const EventSuccessRoomSetupSection({
    super.key,
    required this.layoutsState,
    required this.selectedLayoutId,
    required this.usesWholeGroup,
    required this.enabled,
    required this.isSavingLayout,
    required this.onSelected,
    required this.onSaveLayout,
    this.saveError,
  });

  final CatchAsyncState<List<EventSuccessLayout>> layoutsState;
  final String? selectedLayoutId;
  final bool usesWholeGroup;
  final bool enabled;
  final bool isSavingLayout;
  final Object? saveError;
  final ValueChanged<String> onSelected;
  final Future<EventSuccessLayout> Function(EventSuccessLayout layout)
  onSaveLayout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (usesWholeGroup) {
      return CatchSection(
        children: [
          CatchField.content(
            copy: catchFieldCopy(context.l10n),
            title: context.l10n.hostsEventSuccessStepRoomLayoutWholeGroupTitle,
            body: context.l10n.hostsEventSuccessStepRoomLayoutWholeGroupBody,
          ),
        ],
      );
    }

    final l10n = context.l10n;
    final title = l10n.hostsEventSuccessStepRoomLayoutTitle;
    final layouts = layoutsState.value ?? const <EventSuccessLayout>[];
    final error = layouts.isEmpty ? layoutsState.error : null;
    // Making a layout works whatever happened to the saved ones, so its row
    // keeps its own list under them.
    return CatchStack(
      children: [
        if (error != null)
          CatchSection.failed(
            title: title,
            message: l10n.loadFailedRoomLayouts,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: () => readsThatFailedWith(error).forEach(ref.invalidate),
          )
        else if (layouts.isEmpty && layoutsState.isFetching)
          CatchSection.loading(title: title)
        else
          CatchSection(
            title: title,
            whenEmpty: CatchEmptyReason.fillsItself(
              title: l10n.emptyRoomSetupLayoutsTitle,
            ),
            children: [
              for (final layout in layouts)
                CatchField.nav(
                  copy: catchFieldCopy(l10n),
                  title: layout.label,
                  body: l10n.hostsEventSuccessStepRoomLayoutUnitCount(
                    count: layout.units.length,
                  ),
                  valueText: selectedLayoutId == layout.layoutId
                      ? l10n.hostsEventSuccessStepRoomLayoutSelected
                      : null,
                  showChevron: false,
                  onTap: enabled ? () => onSelected(layout.layoutId) : null,
                ),
            ],
          ),
        CatchSection(
          footer: CatchText(
            l10n.hostsEventSuccessStepRoomLayoutSubtitle,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            CatchField.add(
              copy: catchFieldCopy(l10n),
              title: l10n.hostsEventSuccessStepRoomLayoutCreate,
              onTap: enabled && !isSavingLayout
                  ? () => _createLayout(context)
                  : null,
            ),
            if (saveError != null)
              CatchLocalizedErrorBanner(
                saveError!,
                context: AppErrorContext.event,
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _createLayout(BuildContext context) async {
    final draft = await showCatchBottomSheet<EventSuccessLayout>(
      context: context,
      builder: (context) => const _EventSuccessLayoutAuthorSheet(),
    );
    if (draft == null || !context.mounted) return;
    final saved = await onSaveLayout(draft);
    if (!context.mounted) return;
    onSelected(saved.layoutId);
  }
}

class _EventSuccessLayoutAuthorSheet extends StatefulWidget {
  const _EventSuccessLayoutAuthorSheet();

  @override
  State<_EventSuccessLayoutAuthorSheet> createState() =>
      _EventSuccessLayoutAuthorSheetState();
}

class _EventSuccessLayoutAuthorSheetState
    extends State<_EventSuccessLayoutAuthorSheet> {
  final _labelController = TextEditingController();
  var _shape = EventSuccessLayoutShape.round;
  var _unitCount = 6;
  var _unitCapacity = 4;
  var _columnCount = 3;
  String? _labelError;

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unitListContract =
        CatchContractConstraints.upsertEventSuccessLayoutCallablePayloadUnits;
    final capacityContract = CatchContractConstraints
        .upsertEventSuccessLayoutCallablePayloadUnitsItemsCapacity;
    final gridContract = CatchContractConstraints
        .upsertEventSuccessLayoutCallablePayloadUnitsItemsGridX;
    final minUnits = unitListContract.minItems ?? 1;
    final maxUnits = unitListContract.maxItems ?? 200;
    final minCapacity = capacityContract.minimum ?? 1;
    final maxCapacity = capacityContract.maximum ?? 1000;
    final maxColumns = (gridContract.maximum ?? 199) + 1;
    return CatchSheet.standard(
      title: context.l10n.hostsEventSuccessStepRoomLayoutAuthorTitle,
      subtitle: context.l10n.hostsEventSuccessStepRoomLayoutAuthorSubtitle,
      child: CatchSectionList(
        emptyStateOmitted: true,
        children: [
          CatchSection(
            children: [
              CatchField.input(
                copy: catchFieldCopy(context.l10n),
                title: context.l10n.hostsEventSuccessStepRoomLayoutName,
                contract: CatchContractConstraints
                    .upsertEventSuccessLayoutCallablePayloadLabel,
                controller: _labelController,
                error: _labelError,
                onChanged: (_) {
                  if (_labelError != null) {
                    setState(() => _labelError = null);
                  }
                },
              ),
              CatchField<EventSuccessLayoutShape>.select(
                copy: catchFieldCopy(context.l10n),
                title: context.l10n.hostsEventSuccessStepRoomLayoutShape,
                contract: CatchContractConstraints
                    .upsertEventSuccessLayoutCallablePayloadUnitsItemsShape,
                contractValueBuilder: (shape) => shape.wireName,
                values: EventSuccessLayoutShape.values,
                itemLabelBuilder: (shape) => _shapeLabel(context, shape),
                value: _shape,
                onChanged: (shape) {
                  if (shape != null) setState(() => _shape = shape);
                },
              ),
              CatchField.stepper(
                copy: catchFieldCopy(context.l10n),
                title: context.l10n.hostsEventSuccessStepRoomLayoutUnits,
                contract: unitListContract,
                value: _unitCount,
                min: minUnits,
                max: maxUnits,
                decreaseSemanticLabel:
                    context.l10n.hostsEventSuccessStepRoomLayoutDecreaseUnits,
                increaseSemanticLabel:
                    context.l10n.hostsEventSuccessStepRoomLayoutIncreaseUnits,
                onChanged: (value) => setState(() {
                  _unitCount = value.toInt();
                  if (_columnCount > _unitCount) _columnCount = _unitCount;
                }),
              ),
              CatchField.stepper(
                copy: catchFieldCopy(context.l10n),
                title: context.l10n.hostsEventSuccessStepRoomLayoutCapacity,
                contract: capacityContract,
                value: _unitCapacity,
                min: minCapacity,
                max: maxCapacity,
                decreaseSemanticLabel: context
                    .l10n
                    .hostsEventSuccessStepRoomLayoutDecreaseCapacity,
                increaseSemanticLabel: context
                    .l10n
                    .hostsEventSuccessStepRoomLayoutIncreaseCapacity,
                onChanged: (value) =>
                    setState(() => _unitCapacity = value.toInt()),
              ),
              CatchField.stepper(
                copy: catchFieldCopy(context.l10n),
                title: context.l10n.hostsEventSuccessStepRoomLayoutColumns,
                contract: gridContract,
                value: _columnCount,
                min: 1,
                max: maxColumns.clamp(1, _unitCount),
                decreaseSemanticLabel:
                    context.l10n.hostsEventSuccessStepRoomLayoutDecreaseColumns,
                increaseSemanticLabel:
                    context.l10n.hostsEventSuccessStepRoomLayoutIncreaseColumns,
                onChanged: (value) =>
                    setState(() => _columnCount = value.toInt()),
              ),
            ],
          ),
          CatchButton(
            label: context.l10n.hostsEventSuccessStepRoomLayoutSave,
            fullWidth: true,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  void _save() {
    final label = _labelController.text.trim();
    if (label.isEmpty) {
      setState(
        () => _labelError =
            context.l10n.hostsEventSuccessStepRoomLayoutNameRequired,
      );
      return;
    }
    Navigator.of(context).pop(
      EventSuccessLayout.parametric(
        label: label,
        shape: _shape,
        unitCount: _unitCount,
        unitCapacity: _unitCapacity,
        columnCount: _columnCount,
      ),
    );
  }
}

String _shapeLabel(BuildContext context, EventSuccessLayoutShape shape) =>
    switch (shape) {
      EventSuccessLayoutShape.round =>
        context.l10n.hostsEventSuccessStepRoomLayoutShapeRound,
      EventSuccessLayoutShape.rect =>
        context.l10n.hostsEventSuccessStepRoomLayoutShapeRectangle,
      EventSuccessLayoutShape.row =>
        context.l10n.hostsEventSuccessStepRoomLayoutShapeRow,
      EventSuccessLayoutShape.court =>
        context.l10n.hostsEventSuccessStepRoomLayoutShapeCourt,
      EventSuccessLayoutShape.zone =>
        context.l10n.hostsEventSuccessStepRoomLayoutShapeZone,
    };
