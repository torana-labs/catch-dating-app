import 'dart:async';

import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Shared room-layout setup used by Create Event and post-creation Host Setup.
///
/// Persistence remains owned by the caller so the component can be rendered in
/// fixtures and tests without providers.
class EventSuccessRoomSetupSection extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = l10n.hostsEventSuccessStepRoomLayoutTitle;
    if (usesWholeGroup) {
      return CatchSection(
        title: title,
        children: [
          CatchFactRow(
            label: l10n.hostsEventSuccessStepRoomLayoutWholeGroupTitle,
            value: l10n.hostsEventSuccessStepRoomLayoutWholeGroupBody,
          ),
        ],
      );
    }
    final layouts = layoutsState.value;
    if (layouts == null && layoutsState.isLoading) {
      return EventAssistanceLoadingSection(title: title);
    }
    return CatchSection(
      title: title,
      dividers: CatchSectionPlacement.spaced,
      footer: CatchText(
        l10n.hostsEventSuccessStepRoomLayoutSubtitle,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      children: [
        if (saveError ?? layoutsState.error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        for (final layout in layouts ?? const <EventSuccessLayout>[])
          CatchChoiceTile(
            key: ValueKey('room.layout.${layout.layoutId}'),
            variant: CatchChoiceTileVariant.row,
            contractExemption:
                'One of the saved layouts, which the server checks by its id.',
            title: layout.label,
            subtitle: l10n.hostsEventSuccessStepRoomLayoutUnitCount(
              count: layout.units.length,
            ),
            selected: layout.layoutId == selectedLayoutId,
            onTap: enabled ? () => onSelected(layout.layoutId) : null,
          ),
        if (enabled)
          CatchChoiceTile(
            key: const ValueKey('room.layout.add'),
            variant: CatchChoiceTileVariant.add,
            contractExemption: 'Opens the layout sheet; it saves nothing.',
            title: l10n.hostsEventSuccessStepRoomLayoutCreate,
            onTap: () {
              if (!isSavingLayout) unawaited(_createLayout(context));
            },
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

enum _LayoutField { name }

class _EventSuccessLayoutAuthorSheet extends StatefulWidget {
  const _EventSuccessLayoutAuthorSheet();

  @override
  State<_EventSuccessLayoutAuthorSheet> createState() =>
      _EventSuccessLayoutAuthorSheetState();
}

class _EventSuccessLayoutAuthorSheetState
    extends State<_EventSuccessLayoutAuthorSheet> {
  String _label = '';
  var _shape = EventSuccessLayoutShape.round;
  var _unitCount = 6;
  var _unitCapacity = 4;
  var _columnCount = 3;
  String? _labelError;

  @override
  Widget build(BuildContext context) {
    final unitListContract =
        CatchContractConstraints.upsertEventSuccessLayoutCallablePayloadUnits;
    final capacityContract = CatchContractConstraints
        .upsertEventSuccessLayoutCallablePayloadUnitsItemsCapacity;
    final gridContract = CatchContractConstraints
        .upsertEventSuccessLayoutCallablePayloadUnitsItemsGridX;
    final l10n = context.l10n;
    return CatchFormScope(
      limits: {
        _LayoutField.name: CatchContractConstraints
            .upsertEventSuccessLayoutCallablePayloadLabel
            .limits,
      },
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                field: _LayoutField.name,
                label: l10n.hostsEventSuccessStepRoomLayoutName,
                value: _label,
                error: _labelError,
                onChanged: (value) => setState(() {
                  _label = value;
                  _labelError = null;
                }),
              ),
              CatchChoiceField<EventSuccessLayoutShape>(
                label: l10n.hostsEventSuccessStepRoomLayoutShape,
                value: _shape,
                options: [
                  for (final shape in EventSuccessLayoutShape.values)
                    CatchSelectionMenuItem(
                      value: shape,
                      label: _shapeLabel(context, shape),
                    ),
                ],
                onChanged: (shape) => setState(() => _shape = shape!),
              ),
              CatchStepperField(
                title: l10n.hostsEventSuccessStepRoomLayoutUnits,
                contract: unitListContract,
                value: _unitCount,
                min: unitListContract.minItems ?? 1,
                max: unitListContract.maxItems ?? 200,
                decreaseSemanticLabel:
                    l10n.hostsEventSuccessStepRoomLayoutDecreaseUnits,
                increaseSemanticLabel:
                    l10n.hostsEventSuccessStepRoomLayoutIncreaseUnits,
                onChanged: (value) => setState(() {
                  _unitCount = value;
                  if (_columnCount > value) _columnCount = value;
                }),
              ),
              CatchStepperField(
                title: l10n.hostsEventSuccessStepRoomLayoutCapacity,
                contract: capacityContract,
                value: _unitCapacity,
                min: capacityContract.minimum?.toInt() ?? 1,
                max: capacityContract.maximum?.toInt() ?? 1000,
                decreaseSemanticLabel:
                    l10n.hostsEventSuccessStepRoomLayoutDecreaseCapacity,
                increaseSemanticLabel:
                    l10n.hostsEventSuccessStepRoomLayoutIncreaseCapacity,
                onChanged: (value) => setState(() => _unitCapacity = value),
              ),
              CatchStepperField(
                title: l10n.hostsEventSuccessStepRoomLayoutColumns,
                contract: gridContract,
                value: _columnCount,
                min: 1,
                max: ((gridContract.maximum?.toInt() ?? 199) + 1).clamp(
                  1,
                  _unitCount,
                ),
                decreaseSemanticLabel:
                    l10n.hostsEventSuccessStepRoomLayoutDecreaseColumns,
                increaseSemanticLabel:
                    l10n.hostsEventSuccessStepRoomLayoutIncreaseColumns,
                onChanged: (value) => setState(() => _columnCount = value),
              ),
            ],
          ),
        ],
        title: l10n.hostsEventSuccessStepRoomLayoutAuthorTitle,
        subtitle: l10n.hostsEventSuccessStepRoomLayoutAuthorSubtitle,
        primary: CatchDockAction(
          label: l10n.hostsEventSuccessStepRoomLayoutSave,
          onPressed: _save,
        ),
      ),
    );
  }

  void _save() {
    final label = _label.trim();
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
