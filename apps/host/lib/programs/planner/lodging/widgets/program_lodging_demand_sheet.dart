import 'package:catch_host_app/programs/planner/lodging/program_lodging_sheet_save.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// When one guest stays, and what their room needs.
typedef ProgramLodgingDemand = ({
  String guestId,
  String arrival,
  String departure,
  int beds,
  List<String> features,
});

enum _Field { beds }

final _limits = <Object, CatchFieldLimits>{
  _Field.beds: CatchContractConstraints
      .programLodgingConfigDocumentDemandItemsBeds
      .limits,
};

/// One guest who needs a room: their dates, beds and what the room must have.
class ProgramLodgingDemandSheet extends StatefulWidget {
  const ProgramLodgingDemandSheet({
    super.key,
    required this.guests,
    required this.near,
    required this.datesOf,
    required this.onSave,
    this.demand,
    this.onRemove,
  });

  /// Who can be picked, by id.
  final Map<String, String> guests;

  /// The guest being changed; null adds one.
  final ProgramLodgingDemand? demand;

  /// The day the date pickers open on.
  final String? near;

  /// The dates of a stay the guest already has.
  final ({String arrival, String departure})? Function(String guestId) datesOf;
  final Future<void> Function(ProgramLodgingDemand demand) onSave;

  /// Null while the guest shares a room, or has checked in.
  final Future<void> Function()? onRemove;

  @override
  State<ProgramLodgingDemandSheet> createState() =>
      _ProgramLodgingDemandSheetState();
}

class _ProgramLodgingDemandSheetState extends State<ProgramLodgingDemandSheet>
    with ProgramLodgingSheetSave {
  late String? _guestId = widget.demand?.guestId;
  late String? _arrival = widget.demand?.arrival;
  late String? _departure = widget.demand?.departure;
  late int _beds = widget.demand?.beds ?? 1;
  late String _features = widget.demand?.features.join(', ') ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final demand = widget.demand;
    final guestId = _guestId;
    final arrival = _arrival;
    final departure = _departure;
    final days = programLodgingYears(arrival ?? widget.near);
    final featuresError = programLodgingFeaturesError(
      l10n,
      _features,
      all: CatchContractConstraints
          .programLodgingConfigDocumentDemandItemsRequiredFeatures,
      each: CatchContractConstraints
          .programLodgingConfigDocumentDemandItemsRequiredFeaturesItems,
    );
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              if (demand == null)
                CatchChoiceField<String>(
                  key: const ValueKey<String>('lodging-demand-guest'),
                  label: l10n.hostProgramLodgingGuest,
                  placeholder: l10n.hostProgramLodgingPickGuest,
                  value: guestId,
                  options: [
                    for (final MapEntry(:key, :value) in widget.guests.entries)
                      CatchSelectionMenuItem(value: key, label: value),
                  ],
                  onChanged: (id) => setState(() {
                    _guestId = id;
                    if (widget.datesOf(id!) case final dates?) {
                      _arrival = dates.arrival;
                      _departure = dates.departure;
                    }
                  }),
                ),
              CatchDateField(
                key: const ValueKey<String>('lodging-demand-arrival'),
                label: l10n.hostProgramLodgingArrival,
                value: programLodgingDate(arrival),
                first: days.first,
                last: days.last,
                opensOn: programLodgingDate(widget.near),
                onChanged: (day) => setState(
                  () => _arrival = day == null ? null : programLodgingKey(day),
                ),
              ),
              CatchDateField(
                key: const ValueKey<String>('lodging-demand-departure'),
                label: l10n.hostProgramLodgingDeparture,
                value: programLodgingDate(departure),
                first: days.first,
                last: days.last,
                opensOn: programLodgingDate(arrival ?? widget.near),
                onChanged: (day) => setState(
                  () =>
                      _departure = day == null ? null : programLodgingKey(day),
                ),
              ),
              CatchStepperField(
                title: l10n.hostProgramLodgingBeds,
                field: _Field.beds,
                value: _beds,
                onChanged: (beds) => setState(() => _beds = beds),
              ),
              CatchTextField(
                // No contract: each word is a feature of its own, and
                // programLodgingFeaturesError checks them.
                label: l10n.hostProgramLodgingFeatures,
                help: l10n.hostProgramLodgingFeaturesHelp,
                optional: true,
                value: _features,
                error: featuresError,
                onChanged: (text) => setState(() => _features = text),
              ),
            ],
          ),
        ],
        subtitle: demand != null && widget.onRemove == null
            ? l10n.hostProgramLodgingGuestKept
            : null,
        title: demand == null
            ? l10n.hostProgramLodgingAddGuest
            : widget.guests[demand.guestId]!,
        error: errorText,
        primary: CatchDockAction(
          key: const ValueKey<String>('lodging-demand-save'),
          label: l10n.hostProgramLodgingAddDemand,
          loading: saving,
          onPressed:
              guestId == null ||
                  arrival == null ||
                  departure == null ||
                  departure.compareTo(arrival) <= 0 ||
                  featuresError != null
              ? null
              : () => save(
                  () => widget.onSave((
                    guestId: guestId,
                    arrival: arrival,
                    departure: departure,
                    beds: _beds,
                    features: programLodgingFeatures(_features),
                  )),
                ),
        ),
        secondary: switch (widget.onRemove) {
          final remove? => CatchDockAction(
            label: l10n.hostProgramLodgingRemove,
            destructive: true,
            onPressed: () => save(remove),
          ),
          null => null,
        },
      ),
    );
  }
}
