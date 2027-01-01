import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/widgets/create_kind_section.dart';
import 'package:catch_host_app/create/widgets/create_optional_section.dart';
import 'package:catch_host_app/create/widgets/create_photos_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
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

  /// Fields an edit adds under the description.
  final List<Widget> trailing;

  static const _paces = ['easy', 'moderate', 'fast', 'competitive'];

  @override
  Widget build(BuildContext context) {
    final draft = state.draft;
    final format = state.format;
    final edit = state.edit;
    final locked = edit != null && !state.canChange;
    final moving =
        edit?.event.eventFormat.activityKind.isDistanceBased ??
        format == CreateFormat.run;
    final ownKind =
        edit == null && draft.activityKind == ActivityKind.openActivity.name;
    return CatchFormScope(
      limits: createFieldLimits,
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          if (showTitle)
            CatchText(
              context.l10n.hostCreateStepTitle(step: CreateStep.basics.name),
              variant: CatchTextVariant.displaySection,
            ),
          CatchTextField(
            key: const ValueKey<String>('create-name'),
            field: CreateField.name,
            label: context.l10n.hostCreateName,
            value: draft.name ?? '',
            onChanged: locked ? null : onName,
            error: state.problems.contains(CreateProblem.name)
                ? context.l10n.hostCreateNameNeeded
                : null,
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
            CatchNumberField(
              key: const ValueKey<String>('create-distance'),
              field: CreateField.distance,
              label: context.l10n.hostCreateDistance,
              value: num.tryParse(draft.distance ?? ''),
              unit: 'km',
              decimals: 2,
              onChanged: locked
                  ? null
                  : (distance) => onDistance(distance?.toString() ?? ''),
              error: state.problems.contains(CreateProblem.distance)
                  ? _distanceError(context, draft.distance)
                  : null,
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
                        onPressed: locked ? null : () => onPace(pace),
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
          CatchTextField.paragraph(
            key: const ValueKey<String>('create-description'),
            field: CreateField.description,
            label: context.l10n.hostCreateWhatsItLike,
            optional: true,
            value: draft.description ?? '',
            onChanged: locked ? null : onDescription,
          ),
          if (onIncluded != null && onAccessibility != null)
            CreateOptionalSection(
              key: const ValueKey<String>('create-guest-details'),
              title: context.l10n.hostsEventGuestDetailsTitle,
              summary: context.l10n.hostCreateGuestDetailsNote,
              // What is already said shows.
              open:
                  (draft.included ?? '').isNotEmpty ||
                  (draft.accessibility ?? '').isNotEmpty,
              child: CatchStack(
                gap: CatchStackGap.g24,
                children: [
                  CatchText(
                    context.l10n.hostsEventGuestDetailsTitle,
                    variant: CatchTextVariant.labelAction,
                  ),
                  CatchTextField.paragraph(
                    key: CreateEventFormKeys.included,
                    field: CreateField.included,
                    label: context.l10n.hostsEventIncludedTitle,
                    help: context.l10n.hostsEventGuestDetailsVisibility,
                    example: context.l10n.hostsEventIncludedHint,
                    optional: true,
                    lines: 2,
                    value: draft.included ?? '',
                    onChanged: locked ? null : onIncluded,
                  ),
                  CatchTextField.paragraph(
                    key: CreateEventFormKeys.accessibility,
                    field: CreateField.accessibility,
                    label: context.l10n.hostsEventAccessibilityTitle,
                    example: context.l10n.hostsEventAccessibilityHint,
                    optional: true,
                    lines: 2,
                    value: draft.accessibility ?? '',
                    onChanged: locked ? null : onAccessibility,
                  ),
                ],
              ),
            ),
          ...trailing,
        ],
      ),
    );
  }
}

/// Why an edited distance cannot be saved.
String? _distanceError(BuildContext context, String? value) {
  final l10n = context.l10n;
  final distance = num.tryParse((value ?? '').trim());
  if (distance == null) return l10n.hostsEditHostedEventScreenBodyRequired;
  if (distance <= 0) return l10n.hostsEditHostedEventScreenBodyMustBe0;
  final max = createFieldLimits[CreateField.distance]!.max;
  return CatchCopyScope.of(context).outsideLimits(null, '$max km');
}
