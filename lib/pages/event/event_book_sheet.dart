import 'dart:async';

import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/pages/event/event_run_questions_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keys the booking flow's sheets expose to tests.
abstract final class EventBookSheetKeys {
  static const confirm = ValueKey<String>('event_book_sheet.confirm');
  static const runContinue = ValueKey<String>('event_book_sheet.run_continue');
  static ValueKey<String> pace(EventRunPace pace) =>
      ValueKey<String>('event_book_sheet.pace.${pace.name}');
  static const distances = ValueKey<String>('event_book_sheet.distances');
}

/// The Book sheet the dock opens: the event, the place the guest is booking
/// and its price, then one action. It returns true when the guest confirms;
/// the dock then runs the booking path it already had, unchanged.
///
/// A run whose guest has not told us their pace asks two running questions
/// first, saves them to the profile, then shows the place. With [books]
/// false the sheet asks only the questions, for a waitlist or a request.
class EventBookSheet extends ConsumerStatefulWidget {
  const EventBookSheet({
    super.key,
    required this.event,
    this.price,
    this.placesNote,
    this.phoneNumber,
    this.runQuestionsFor,
    this.books = true,
  });

  final Event event;

  /// The formatted price of one place, or null when it is free.
  final String? price;

  /// How many places are left, when that is worth saying.
  final String? placesNote;

  /// The guest's own verified number, shown so they know where updates go.
  final String? phoneNumber;

  /// The guest to ask the running questions, or null to go straight to the
  /// place.
  final UserProfile? runQuestionsFor;

  /// Whether the sheet ends in the place and its price.
  final bool books;

  @override
  ConsumerState<EventBookSheet> createState() => _EventBookSheetState();
}

class _EventBookSheetState extends ConsumerState<EventBookSheet> {
  late bool _asking = widget.runQuestionsFor != null;
  EventRunPace? _pace;
  final Set<PreferredDistance> _distances = {};

  @override
  void initState() {
    super.initState();
    final profile = widget.runQuestionsFor;
    if (profile == null) return;
    _pace = EventRunPace.forRange(
      profile.paceMinSecsPerKm,
      profile.paceMaxSecsPerKm,
    );
    _distances.addAll(profile.preferredDistances);
  }

  Future<void> _save() async {
    final profile = widget.runQuestionsFor;
    final pace = _pace;
    if (profile == null || pace == null) return;
    if (ref.read(EventRunQuestionsController.saveMutation).isPending) return;
    try {
      await EventRunQuestionsController.saveMutation.run(
        ref,
        (tx) => tx
            .get(eventRunQuestionsControllerProvider.notifier)
            .save(
              userProfile: profile,
              pace: pace,
              distances: [
                for (final distance in PreferredDistance.values)
                  if (_distances.contains(distance)) distance,
              ],
            ),
      );
    } on Object {
      // The mutation holds the error, and this step shows it; a failed save
      // never moves on to the place or the payment.
      return;
    }
    if (!mounted) return;
    if (widget.books) {
      setState(() => _asking = false);
    } else {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_asking) {
      return _PlaceStep(
        event: widget.event,
        price: widget.price,
        placesNote: widget.placesNote,
        phoneNumber: widget.phoneNumber,
      );
    }
    final mutation = ref.watch(EventRunQuestionsController.saveMutation);
    return _RunQuestionsStep(
      pace: _pace,
      distances: _distances,
      books: widget.books,
      saving: mutation.isPending,
      error: mutation.hasError
          ? mutationErrorMessage(mutation, l10n: context.l10n)
          : null,
      onPace: (pace) => setState(() => _pace = pace),
      onDistances: (next) => setState(() {
        _distances
          ..clear()
          ..addAll(next);
      }),
      onContinue: () => unawaited(_save()),
    );
  }
}

/// The run's two questions: an easy pace from four bands and the usual
/// distances, then the step's one action.
class _RunQuestionsStep extends StatelessWidget {
  const _RunQuestionsStep({
    required this.pace,
    required this.distances,
    required this.books,
    required this.saving,
    required this.error,
    required this.onPace,
    required this.onDistances,
    required this.onContinue,
  });

  final EventRunPace? pace;
  final Set<PreferredDistance> distances;
  final bool books;
  final bool saving;
  final String? error;
  final ValueChanged<EventRunPace> onPace;
  final ValueChanged<Set<PreferredDistance>> onDistances;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = this.error;
    return CatchSheet.standard(
      title: l10n.eventRunQuestionsTitle,
      subtitle: l10n.eventRunQuestionsSubtitle,
      pinFooter: true,
      footer: CatchButton.sheet(
        key: EventBookSheetKeys.runContinue,
        role: CatchButtonEmphasis.commit,
        label: books
            ? l10n.eventRunQuestionsContinueToBooking
            : l10n.eventRunQuestionsContinue,
        status: saving ? CatchButtonStatus.loading : CatchButtonStatus.idle,
        onPressed: pace == null ? null : onContinue,
      ),
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.eventRunQuestionsPace,
                variant: CatchTextVariant.titleRow,
              ),
              for (final row in const [
                [EventRunPace.chatty, EventRunPace.steady],
                [EventRunPace.brisk, EventRunPace.quick],
              ])
                CatchStack(
                  direction: CatchStackDirection.row,
                  equal: true,
                  gap: CatchStackGap.g8,
                  children: [
                    for (final band in row)
                      CatchChoiceTile(
                        key: EventBookSheetKeys.pace(band),
                        variant: CatchChoiceTileVariant.tile,
                        format: CatchFormat.run,
                        contractExemption:
                            'A pace band; it saves as the running pace range '
                            'on the profile.',
                        title: switch (band) {
                          EventRunPace.chatty => l10n.eventRunPaceChatty,
                          EventRunPace.steady => l10n.eventRunPaceSteady,
                          EventRunPace.brisk => l10n.eventRunPaceBrisk,
                          EventRunPace.quick => l10n.eventRunPaceQuick,
                        },
                        subtitle: switch (band) {
                          EventRunPace.chatty => l10n.eventRunPaceChattyRange,
                          EventRunPace.steady => l10n.eventRunPaceSteadyRange,
                          EventRunPace.brisk => l10n.eventRunPaceBriskRange,
                          EventRunPace.quick => l10n.eventRunPaceQuickRange,
                        },
                        selected: pace == band,
                        onTap: saving ? null : () => onPace(band),
                      ),
                  ],
                ),
            ],
          ),
          CatchSection.fieldRows(
            children: [
              CatchField<PreferredDistance>.choices(
                copy: catchFieldCopy(l10n),
                key: EventBookSheetKeys.distances,
                title: l10n.eventRunQuestionsDistance,
                contract: CatchContractConstraints
                    .updateUserProfilePatchActivityPreferencesRunningPreferredDistances,
                contractValueBuilder: (value) => value.name,
                values: PreferredDistance.values,
                itemLabelBuilder: (value) => value.label,
                selected: distances,
                onSelectionChanged: saving ? null : onDistances,
                mode: CatchChipMode.multiple,
                allowEmptySelection: true,
                disclosureMode: CatchFieldMode.controlledExpanded,
              ),
            ],
          ),
          CatchText(
            l10n.eventRunQuestionsNote,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
          if (error != null)
            CatchText(
              error,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.danger,
            ),
        ],
      ),
    );
  }
}

/// The place being booked, its price and the guest's number, then Book or
/// Pay.
class _PlaceStep extends StatelessWidget {
  const _PlaceStep({
    required this.event,
    required this.price,
    required this.placesNote,
    required this.phoneNumber,
  });

  final Event event;
  final String? price;
  final String? placesNote;
  final String? phoneNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final price = this.price;
    final phoneNumber = this.phoneNumber?.trim();
    return CatchSheet.standard(
      title: l10n.eventBookSheetTitle(title: event.title),
      subtitle: [
        event.longDateLabel,
        event.timeRangeLabel,
        if (event.locationName.trim().isNotEmpty) event.locationName,
      ].join(' · '),
      pinFooter: true,
      footer: CatchButton.sheet(
        key: EventBookSheetKeys.confirm,
        role: CatchButtonEmphasis.commit,
        label: price == null
            ? l10n.eventBookSheetConfirmFree
            : l10n.eventBookSheetPay(price: price),
        onPressed: () => Navigator.of(context).pop(true),
      ),
      child: CatchSection.fieldRows(
        children: [
          CatchField.read(
            copy: catchFieldCopy(l10n),
            title: l10n.eventBookSheetPlace,
            valueText: price ?? l10n.eventBookSheetFree,
            body: placesNote,
          ),
          if (phoneNumber != null && phoneNumber.isNotEmpty)
            CatchField.read(
              copy: catchFieldCopy(l10n),
              title: l10n.eventBookSheetNumber,
              valueText: phoneNumber,
            ),
        ],
      ),
    );
  }
}

/// Opens the Book sheet and resolves to whether the guest confirmed. Pass
/// [runQuestionsFor] to ask a run's questions before the place.
Future<bool> showEventBookSheet(
  BuildContext context, {
  required Event event,
  String? price,
  String? placesNote,
  String? phoneNumber,
  UserProfile? runQuestionsFor,
}) async {
  final confirmed = await showCatchBottomSheet<bool>(
    context: context,
    builder: (_) => EventBookSheet(
      event: event,
      price: price,
      placesNote: placesNote,
      phoneNumber: phoneNumber,
      runQuestionsFor: runQuestionsFor,
    ),
  );
  return confirmed ?? false;
}

/// Asks a run's questions on their own, before a waitlist or a request, and
/// resolves to whether the answers were saved.
Future<bool> showEventRunQuestionsSheet(
  BuildContext context, {
  required Event event,
  required UserProfile userProfile,
}) async {
  final saved = await showCatchBottomSheet<bool>(
    context: context,
    builder: (_) => EventBookSheet(
      event: event,
      runQuestionsFor: userProfile,
      books: false,
    ),
  );
  return saved ?? false;
}

/// The price the Book sheet shows for one place, or null when it is free.
String? eventBookSheetPrice(Event event, int priceInPaise) => priceInPaise > 0
    ? EventFormatters.priceInPaise(priceInPaise, currencyCode: event.currency)
    : null;
