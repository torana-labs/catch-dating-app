import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/widgets/create_kind_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/media/ordered_photo_grid.dart';
import 'package:catch_platform/media/ordered_photo_picker.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Step one in board order: the photos and one add card, the name, the
/// format chips with the chosen format's note, and what it is like. A
/// social run adds distance and pace, as its note says. With [onIncluded]
/// and [onAccessibility] it adds the guest details shown on the event: what
/// is included and how accessible it is.
///
/// Tapping a photo gives its options, and a line under the photos offers
/// Retry for what did not go through. Editing a saved event keeps its format,
/// checks the distance of a moving event, and adds [trailing] fields under
/// the guest details.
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

  /// The options of the photo at this address; null leaves photos untappable.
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

  static const _photoContract = CatchContractConstraints
      .updatePrivateEventDetailsCallablePayloadDetailsEventPhotos;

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
    final photosBusy = state.uploadingPhotos || state.working;
    final photosOpen = state.canAddPhotos && !photosBusy;
    final onPhoto = photosOpen ? this.onPhoto : null;
    final photosMissing = state.photosNotAdded;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        if (showTitle)
          CatchText(
            context.l10n.hostCreateStepTitle(step: CreateStep.basics.name),
            variant: CatchTextVariant.displaySection,
          ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            OrderedPhotoGrid(
              photos: [
                for (final url in state.photoUrls)
                  OrderedPhotoPreview(id: url, imageUrl: url),
              ],
              maxPhotos: maxPhotos ?? _photoContract.maxItems,
              addLabel: context.l10n.hostCreateAddPhoto,
              addKey: const ValueKey<String>('create-add-photo'),
              contract: _photoContract,
              // A cancelled event shows its photos and takes no more.
              showAdd: !(edit?.cancelled ?? false),
              onAdd: photosOpen ? onAddPhoto : null,
              onPhoto: onPhoto == null ? null : (photo) => onPhoto(photo.id),
            ),
            if (photosMissing > 0 || state.photoChangeUnsaved)
              CatchNotice.inline(
                key: const ValueKey<String>('create-photos-retry'),
                tone: CatchNoticeTone.danger,
                body: photosMissing > 0
                    ? context.l10n.hostCreatePhotosNotAdded(
                        count: photosMissing,
                      )
                    : context.l10n.hostCreatePhotoChangeNotSaved,
                action: CatchNoticeAction(
                  label: context.l10n.coreOrderedPhotoPickerActionRetry,
                  onPressed: photosBusy ? null : onRetryPhotos,
                ),
              ),
            if (state.eventId == null)
              CatchText(
                context.l10n.hostCreateAddPhotoLater,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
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
            CatchText(
              state.problems.contains(CreateProblem.format)
                  ? context.l10n.hostCreateFormatNeeded
                  : context.l10n.hostCreateFormatNote(
                      format: (format ?? CreateFormat.quiz).name,
                    ),
              variant: CatchTextVariant.bodySmall,
              tone: state.problems.contains(CreateProblem.format)
                  ? CatchTextTone.danger
                  : CatchTextTone.secondary,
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
            ],
          ),
        ],
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('create-description'),
            copy: copy,
            title: context.l10n.hostCreateWhatsItLike,
            contract: CatchContractConstraints
                .updatePrivateEventDetailsCallablePayloadDetailsDescription,
            initialValue: draft.description ?? '',
            onChanged: onDescription,
            states: states,
            minLines: 3,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            maxLength: 2000,
          ),
        ),
        if (onIncluded != null && onAccessibility != null) ...[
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
