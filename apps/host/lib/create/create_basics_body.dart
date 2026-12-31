import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/widgets/create_kind_section.dart';
import 'package:catch_host_app/create/widgets/create_optional_section.dart';
import 'package:catch_host_app/create/widgets/create_photos_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Step one: what an event cannot do without comes first, then the extras.
/// The name, the format chips with the chosen format's note, and the distance
/// and pace of a social run; then the photos and what it is like. With
/// [onIncluded] and [onAccessibility] it ends with the guest information
/// shown on the event, folded into one row until the host opens it.
///
/// Photos can be picked before the event exists; see [CreatePhotosSection].
/// Editing a saved event keeps its format, checks the distance of a moving
/// event, and adds [trailing] fields under the guest information.
class CreateBasicsBody extends StatelessWidget {
  const CreateBasicsBody({
    super.key,
    required this.state,
    required this.onName,
    required this.onFormat,
    required this.onDescription,
    required this.onDistance,
    required this.onPace,
    required this.onAddPhoto,
    this.onPhoto,
    this.onRetryPhotos,
    this.onKindName,
    this.onRunStyle,
    this.onResult,
    this.onIncluded,
    this.onAccessibility,
    this.maxPhotos,
    this.showTitle = false,
    this.trailing = const <Widget>[],
  });

  final CreateFlowState state;
  final ValueChanged<String> onName;
  final ValueChanged<CreateFormat> onFormat;
  final ValueChanged<String> onDescription;
  final ValueChanged<String> onDistance;
  final ValueChanged<String> onPace;
  final VoidCallback onAddPhoto;

  /// The options of the photo with this id; null leaves photos untappable.
  final ValueChanged<String>? onPhoto;

  /// Sends the photos, or the photo change, that did not go through.
  final VoidCallback? onRetryPhotos;

  /// The host's own kind of event: its name, how it runs and what it records.
  /// Null leaves them off; a saved event keeps its format.
  final ValueChanged<String>? onKindName;
  final ValueChanged<EventInteractionModel>? onRunStyle;
  final ValueChanged<EventSuccessUnitOutcome>? onResult;
  final ValueChanged<String>? onIncluded;
  final ValueChanged<String>? onAccessibility;

  /// The most photos an event takes, after which the add card goes. Null
  /// reads the event contract, which sets no limit today.
  final int? maxPhotos;

  /// The desktop editor names the step above the form.
  final bool showTitle;

  /// Fields an edit adds under the guest information.
  final List<Widget> trailing;

  static const _paces = ['easy', 'moderate', 'fast', 'competitive'];

  @override
  Widget build(BuildContext context) {
    final copy = catchFieldCopy(context.l10n);
    final draft = state.draft;
    final format = state.format;
    final edit = state.edit;
    final states = <WidgetState>{
      if (edit != null && !state.canChange) WidgetState.disabled,
    };
    final moving =
        edit?.event.eventFormat.activityKind.isDistanceBased ??
        format == CreateFormat.run;
    final ownKind =
        edit == null && draft.activityKind == ActivityKind.openActivity.name;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        if (showTitle)
          CatchText(
            context.l10n.hostCreateStepTitle(step: CreateStep.basics.name),
            variant: CatchTextVariant.displaySection,
          ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('create-name'),
            copy: copy,
            title: context.l10n.hostCreateName,
            contract: CatchContractConstraints
                .createPrivateEventSetupCallablePayloadBasicsName,
            initialValue: draft.name ?? '',
            onChanged: onName,
            states: states,
            textInputAction: TextInputAction.next,
            errorText: state.problems.contains(CreateProblem.name)
                ? context.l10n.hostCreateNameNeeded
                : null,
          ),
        ),
        CatchStack(
          children: [
            CatchText(
              context.l10n.hostCreateFormat,
              variant: CatchTextVariant.labelAction,
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              children: [
                for (final option in CreateFormat.values)
                  CatchChip.choice(
                    key: ValueKey<String>('create-format-${option.name}'),
                    label: context.l10n.hostCreateFormatLabel(
                      format: option.name,
                    ),
                    selected: option == format,
                    mode: CatchChipMode.single,
                    dot: option.tint,
                    colourWhenSelected: true,
                    // A saved event keeps the format it was set up with.
                    onPressed: edit == null ? () => onFormat(option) : null,
                  ),
              ],
            ),
            if (state.problems.contains(CreateProblem.format))
              CatchText(
                context.l10n.hostCreateFormatNeeded,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.danger,
              )
            else if (format != null)
              CatchText(
                context.l10n.hostCreateFormatNote(format: format.name),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
        if (ownKind && onKindName != null)
          CreateKindSection(
            draft: draft,
            enabled: state.canChange,
            onName: onKindName!,
            onRunStyle: onRunStyle,
            onResult: onResult,
          ),
        if (moving) ...[
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('create-distance'),
              copy: copy,
              title: context.l10n.hostCreateDistance,
              contract: CatchContractConstraints
                  .updatePrivateEventDetailsCallablePayloadDetailsDistanceKm,
              initialValue: draft.distance ?? '',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              suffixText: 'km',
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(context.l10n.hostsEditHostedEventScreenBodyDD),
                ),
              ],
              onChanged: onDistance,
              states: states,
              errorText: state.problems.contains(CreateProblem.distance)
                  ? _distanceError(context.l10n, draft.distance)
                  : null,
            ),
          ),
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                context.l10n.hostCreatePace,
                variant: CatchTextVariant.labelAction,
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                wrap: true,
                children: [
                  for (final pace in _paces)
                    CatchChip.choice(
                      label: context.l10n.hostCreatePaceLabel(pace: pace),
                      selected: draft.paceName == pace,
                      mode: CatchChipMode.single,
                      size: CatchChipSize.sm,
                      onPressed: states.isEmpty ? () => onPace(pace) : null,
                    ),
                ],
              ),
              if (state.problems.contains(CreateProblem.pace))
                CatchText(
                  context.l10n.hostCreatePaceNeeded,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.danger,
                ),
            ],
          ),
        ],
        CreatePhotosSection(
          state: state,
          maxPhotos: maxPhotos,
          onAdd: onAddPhoto,
          onPhoto: onPhoto,
          onRetry: onRetryPhotos,
        ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('create-description'),
            copy: copy,
            title: context.l10n.hostCreateWhatsItLike,
            contract: CatchContractConstraints
                .updatePrivateEventDetailsCallablePayloadDetailsDescription,
            labelMode: CatchFieldLabelTextMode.optional,
            initialValue: draft.description ?? '',
            onChanged: onDescription,
            states: states,
            minLines: 3,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            maxLength: 2000,
          ),
        ),
        if (onIncluded != null && onAccessibility != null)
          CreateOptionalSection(
            key: const ValueKey<String>('create-guest-details'),
            title: context.l10n.hostsEventGuestDetailsTitle,
            summary: context.l10n.hostCreateGuestDetailsNote,
            // What is already said shows, and an edit shows every field.
            open:
                edit != null ||
                (draft.included ?? '').isNotEmpty ||
                (draft.accessibility ?? '').isNotEmpty,
            child: CatchStack(
              gap: CatchStackGap.g24,
              children: [
                CatchText(
                  context.l10n.hostsEventGuestDetailsTitle,
                  variant: CatchTextVariant.labelAction,
                ),
                CatchFieldLanes.single(
                  child: CatchField.input(
                    key: CreateEventFormKeys.included,
                    copy: copy,
                    title: context.l10n.hostsEventIncludedTitle,
                    helperText: context.l10n.hostsEventGuestDetailsVisibility,
                    placeholder: context.l10n.hostsEventIncludedHint,
                    contract: CatchContractConstraints
                        .createEventCallablePayloadEventFormatActivityDetailsPublicDetailsIncluded,
                    labelMode: CatchFieldLabelTextMode.optional,
                    initialValue: draft.included ?? '',
                    states: states,
                    minLines: 2,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: onIncluded!,
                  ),
                ),
                CatchFieldLanes.single(
                  child: CatchField.input(
                    key: CreateEventFormKeys.accessibility,
                    copy: copy,
                    title: context.l10n.hostsEventAccessibilityTitle,
                    placeholder: context.l10n.hostsEventAccessibilityHint,
                    contract: CatchContractConstraints
                        .createEventCallablePayloadEventFormatActivityDetailsPublicDetailsAccessibility,
                    labelMode: CatchFieldLabelTextMode.optional,
                    initialValue: draft.accessibility ?? '',
                    states: states,
                    minLines: 2,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: onAccessibility!,
                  ),
                ),
              ],
            ),
          ),
        ...trailing,
      ],
    );
  }
}

/// Why an edited distance cannot be saved.
String _distanceError(AppLocalizations l10n, String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return l10n.hostsEditHostedEventScreenBodyRequired;
  if (double.tryParse(text) == null) {
    return l10n.hostsEditHostedEventScreenBodyInvalid;
  }
  return l10n.hostsEditHostedEventScreenBodyMustBe0;
}
