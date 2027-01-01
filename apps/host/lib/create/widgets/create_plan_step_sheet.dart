import 'package:catch_events/domain/event_content_validation.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_when_body.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// One plan step in a sheet: what happens, a note and how long,
/// with Done, and Remove for a step already in the plan.
///
/// Editing a saved event adds what kind of step it is, when it starts, its
/// own place and, on a route, how far into it the step is.
class CreatePlanStepSheet extends StatefulWidget {
  const CreatePlanStepSheet({
    super.key,
    required this.step,
    required this.isNew,
    required this.onDone,
    required this.onRemove,
    this.event,
    this.onPickPlace,
    this.showRouteDistance = false,
  });

  final EventItineraryItem step;
  final bool isNew;
  final ValueChanged<EventItineraryItem> onDone;
  final VoidCallback onRemove;

  /// The saved event the step is in: a step can begin up to its end, and each
  /// time it can begin shows on the clock.
  final EventDraft? event;

  /// Opens the place picker for the step as edited so far; the screen hands
  /// the step back with its place. Set when editing a saved event, which
  /// also shows the kind and start fields.
  final ValueChanged<EventItineraryItem>? onPickPlace;

  /// The event has a drawn route, so a step can say how far along it is.
  final bool showRouteDistance;

  @override
  State<CreatePlanStepSheet> createState() => _CreatePlanStepSheetState();
}

class _CreatePlanStepSheetState extends State<CreatePlanStepSheet> {
  late EventItineraryItem _step = widget.step;

  @override
  void didUpdateWidget(CreatePlanStepSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new step, or this step handed back with a picked place.
    if (!identical(oldWidget.step, widget.step)) _step = widget.step;
  }

  void _pickPlace() => widget.onPickPlace?.call(_step);

  @override
  Widget build(BuildContext context) {
    final copy = catchFieldCopy(context.l10n);
    final title = _step.title.trim();
    final detailed = widget.onPickPlace != null;
    final place = _step.location;
    final ready =
        title.isNotEmpty &&
        (!detailed || isValidEventItinerary([_step.copyWith(title: title)]));
    return CatchSheet.sections(
      [
        CatchSection(
          dividers: CatchSectionPlacement.none,
          children: [
            CatchField.input(
              key: ValueKey<String>('create-plan-step-title-${_step.id}'),
              copy: copy,
              title: context.l10n.hostCreateStepWhat,
              contract: CatchContractConstraints
                  .updatePrivateEventDetailsCallablePayloadDetailsItineraryItemsTitle,
              initialValue: _step.title,
              maxLength: 80,
              onChanged: (value) =>
                  setState(() => _step = _step.copyWith(title: value)),
            ),
            CatchField.input(
              key: ValueKey<String>('create-plan-step-note-${_step.id}'),
              copy: copy,
              title: context.l10n.hostCreateStepNote,
              contract: CatchContractConstraints
                  .updatePrivateEventDetailsCallablePayloadDetailsItineraryItemsDescription,
              initialValue: _step.description ?? '',
              maxLength: 160,
              onChanged: (value) => setState(
                () => _step = _step.copyWith(
                  description: value.trim().isEmpty ? null : value.trim(),
                ),
              ),
            ),
            CatchDurationField(
              key: const ValueKey<String>('create-plan-step-length'),
              label: context.l10n.hostCreateStepLength,
              minutes: _step.durationMinutes ?? 30,
              // The length it came with stays in reach after another is tried.
              steps: [...planStepLengths, ?widget.step.durationMinutes],
              onChanged: (minutes) => setState(
                () => _step = _step.copyWith(durationMinutes: minutes),
              ),
            ),
            if (detailed) ...[
              CatchChoiceField<int>(
                key: CreateEventFormKeys.itineraryOffset,
                label: context.l10n.hostsEventItineraryFieldOffset,
                value: _step.offsetMinutes,
                options: [
                  for (final minutes in {
                    ..._starts(
                      widget.event?.durationMinutes ??
                          BusinessRules.eventMaxDurationMinutes,
                    ),
                    _step.offsetMinutes,
                  }.toList()..sort())
                    CatchSelectionMenuItem(
                      value: minutes,
                      label: _afterStart(context, minutes),
                      sublabel: createEndClock(
                        widget.event?.eventLocalStartTime,
                        minutes,
                        Localizations.localeOf(context).toLanguageTag(),
                        date: DateTime.tryParse(
                          widget.event?.eventLocalDate ?? '',
                        ),
                      ),
                      searchTerms: ['$minutes'],
                    ),
                ],
                onChanged: (minutes) => setState(
                  () => _step = _step.copyWith(offsetMinutes: minutes!),
                ),
              ),
              CatchChoiceField<EventItineraryKind>(
                key: const ValueKey<String>('create-plan-step-kind'),
                label: context.l10n.hostsEventItineraryFieldKind,
                value: _step.kind,
                options: [
                  for (final kind in EventItineraryKind.values)
                    CatchSelectionMenuItem(
                      value: kind,
                      label: _kindLabel(context, kind),
                    ),
                ],
                onChanged: (kind) =>
                    setState(() => _step = _step.copyWith(kind: kind!)),
              ),
              if (widget.showRouteDistance || _step.routeDistanceMeters != null)
                CatchField.input(
                  key: const ValueKey<String>('event-itinerary-route-distance'),
                  copy: copy,
                  title: context.l10n.hostsItineraryRouteDistance,
                  contract: CatchContractConstraints
                      .createEventCallablePayloadItineraryItemsRouteDistanceMeters,
                  labelMode: CatchFieldLabelTextMode.optional,
                  initialValue: _step.routeDistanceMeters?.toString() ?? '',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  suffixText: 'm',
                  onChanged: (value) => setState(
                    () => _step = _step.copyWith(
                      routeDistanceMeters: int.tryParse(value.trim()),
                    ),
                  ),
                ),
            ],
          ],
        ),
        if (detailed)
          CatchSection(
            title: context.l10n.hostsEventItineraryLocationTitle,
            action: place == null
                ? null
                : CatchSectionAction(
                    label: context.l10n.hostsEventItineraryLocationRemove,
                    onPressed: () =>
                        setState(() => _step = _step.copyWith(location: null)),
                  ),
            children: [
              CatchLinkRow(
                key: const ValueKey<String>('create-plan-step-place'),
                icon: CatchIcons.location,
                title:
                    place?.name ??
                    context.l10n.hostsEventItineraryLocationEmpty,
                onTap: _pickPlace,
              ),
            ],
          ),
      ],
      key: const ValueKey<String>('create-plan-step-sheet'),
      title: widget.isNew
          ? context.l10n.hostCreateAddStep
          : context.l10n.hostCreateEditStep,
      primary: CatchDockAction(
        key: const ValueKey<String>('create-plan-step-done'),
        label: context.l10n.hostCreateDone,
        onPressed: ready
            ? () => widget.onDone(_step.copyWith(title: title))
            : null,
      ),
      secondary: widget.isNew
          ? null
          : CatchDockAction(
              key: const ValueKey<String>('create-plan-step-remove'),
              label: context.l10n.hostCreateRemoveStep,
              destructive: true,
              onPressed: widget.onRemove,
            ),
    );
  }
}

/// The lengths a plan step is offered, in minutes: every five up to an hour,
/// every fifteen up to three, then whole hours up to twelve.
final planStepLengths = [
  for (var minutes = 5; minutes <= 60; minutes += 5) minutes,
  for (var minutes = 75; minutes <= 180; minutes += 15) minutes,
  for (var hours = 4; hours <= 12; hours++) hours * 60,
];

/// Minutes after the start a step of an event of [eventMinutes] may begin:
/// close together in the first hours, where most steps are, then further apart.
Iterable<int> _starts(int eventMinutes) sync* {
  for (var minutes = 0; minutes <= eventMinutes;) {
    yield minutes;
    minutes += minutes < 180
        ? 5
        : minutes < 720
        ? 15
        : 60;
  }
}

String _afterStart(BuildContext context, int minutes) => minutes == 0
    ? context.l10n.hostCreateStepAtStart
    : context.l10n.hostCreateStepAfterStart(
        length: CatchCopyScope.of(context).duration(minutes),
      );

String _kindLabel(BuildContext context, EventItineraryKind kind) =>
    switch (kind) {
      EventItineraryKind.gather => context.l10n.hostsEventItineraryKindGather,
      EventItineraryKind.activity =>
        context.l10n.hostsEventItineraryKindActivity,
      EventItineraryKind.stop => context.l10n.hostsEventItineraryKindStop,
      EventItineraryKind.breakTime => context.l10n.hostsEventItineraryKindBreak,
      EventItineraryKind.transition =>
        context.l10n.hostsEventItineraryKindTransition,
      EventItineraryKind.finish => context.l10n.hostsEventItineraryKindFinish,
    };
