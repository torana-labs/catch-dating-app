import 'dart:async';

import 'package:catch_host_app/programs/planner/widgets/program_journey_guests_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// How someone arrives, as the sheet leaves it: what
/// `upsertProgramTravelLeg` takes.
@immutable
class HostProgramJourneyDraft {
  const HostProgramJourneyDraft({
    required this.guestIds,
    required this.passengers,
    required this.luggageUnits,
    this.flightNumber,
    this.arrivesAt,
    this.international = false,
    this.pickupPointId,
    this.hotelId,
    this.destination,
    this.oneCar = false,
    this.leaveCar = false,
  });

  /// Who arrives this way. A new journey is saved once for each of them.
  final List<String> guestIds;
  final String? flightNumber;
  final DateTime? arrivesAt;
  final bool international;
  final String? pickupPointId;

  /// Where they are taken: a hotel, or [destination] when it is null.
  final String? hotelId;
  final String? destination;
  final int passengers;
  final int luggageUnits;

  /// Keep everyone in [guestIds] in the same car.
  final bool oneCar;

  /// Take them out of the car they share instead of saving anything.
  final bool leaveCar;
}

const _pickedExemption = 'Shows what the picker chose; nobody types here.';

/// How guests arrive: their flight, when they land, where they are met and
/// where they are taken. A new journey is for everyone picked, who then ride
/// together; changing one is for its own guest. Save returns a
/// [HostProgramJourneyDraft]; nothing is written here.
class HostProgramJourneySheet extends StatefulWidget {
  const HostProgramJourneySheet({
    super.key,
    required this.firstDay,
    required this.pickupPoints,
    required this.hotels,
    this.guests = const [],
    this.journey,
  });

  /// The program's first day, where the date picker opens.
  final DateTime firstDay;
  final List<ProgramStation> pickupPoints;
  final List<ProgramHotel> hotels;

  /// Who a new journey can be for: the guests with none yet.
  final List<ProgramGuestRow> guests;

  /// The journey being changed; null for a new one.
  final ArrivalsRosterRow? journey;

  @override
  State<HostProgramJourneySheet> createState() =>
      _HostProgramJourneySheetState();
}

class _HostProgramJourneySheetState extends State<HostProgramJourneySheet> {
  static const _elsewhere = '';
  static final _designator = RegExp(r'^[A-Z0-9]{2,3}-?[0-9]{1,4}[A-Z]?$');

  late final _flight = TextEditingController(
    text: widget.journey?.flightNumber,
  );
  late final _destination = TextEditingController(
    text: widget.journey?.destinationHotelId == null
        ? widget.journey?.destinationLabel
        : null,
  );
  late DateTime? _day = switch (widget.journey?.scheduledArrivalAt) {
    final at? => DateUtils.dateOnly(at),
    null => null,
  };
  late TimeOfDay? _time = switch (widget.journey?.scheduledArrivalAt) {
    final at? => TimeOfDay.fromDateTime(at),
    null => null,
  };
  late bool _international = widget.journey?.international ?? false;
  late String? _pickupPointId = widget.journey == null
      ? widget.pickupPoints.singleOrNull?.pickupPointId
      : widget.journey!.pickupPointId;
  late String? _hotelId = widget.journey == null
      ? widget.hotels.singleOrNull?.hotelId
      : widget.journey!.destinationHotelId ?? _elsewhere;
  late int _passengers = widget.journey?.passengers ?? 1;
  late int _luggage = widget.journey?.luggageUnits ?? 1;
  final Set<String> _guestIds = {};
  bool _oneCar = true;

  @override
  void dispose() {
    _flight.dispose();
    _destination.dispose();
    super.dispose();
  }

  /// The designator without the space people type: "6E 2134" is 6E2134.
  String get _flightNumber =>
      _flight.text.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// The saved number stays as it is until someone edits it.
  bool get _flightReady =>
      _flightNumber.isEmpty ||
      _flight.text == widget.journey?.flightNumber ||
      _designator.hasMatch(_flightNumber);

  bool get _toHotel => _hotelId != null && _hotelId != _elsewhere;

  /// People in one car share its pickup point and hotel.
  bool get _sharesCar => widget.journey?.partyId != null;

  /// The most journeys one car party holds.
  static const _carLimit = 50;
  bool get _canShare => _guestIds.length > 1 && _guestIds.length <= _carLimit;

  bool get _ready =>
      (widget.journey != null || _guestIds.isNotEmpty) &&
      _flightReady &&
      (_day == null) == (_time == null) &&
      (_toHotel || _destination.text.trim().isNotEmpty);

  void _save() {
    final day = _day;
    final time = _time;
    final flight = _flight.text == widget.journey?.flightNumber
        ? _flight.text
        : _flightNumber;
    Navigator.of(context).pop(
      HostProgramJourneyDraft(
        guestIds: [
          if (widget.journey case final journey?)
            journey.guestId
          else
            for (final guest in widget.guests)
              if (_guestIds.contains(guest.guestId)) guest.guestId,
        ],
        flightNumber: flight.isEmpty ? null : flight,
        arrivesAt: day == null || time == null
            ? null
            : DateTime(day.year, day.month, day.day, time.hour, time.minute),
        international: _international,
        pickupPointId: _pickupPointId,
        hotelId: _toHotel ? _hotelId : null,
        destination: _toHotel ? null : _destination.text.trim(),
        passengers: _guestIds.length > 1 ? 1 : _passengers,
        luggageUnits: _luggage,
        oneCar: _canShare && _oneCar,
      ),
    );
  }

  Future<void> _pickDay() async {
    final picked = await showCatchDatePicker(
      context: context,
      initialDate: _day ?? widget.firstDay,
      firstDate: widget.firstDay.subtract(const Duration(days: 60)),
      lastDate: widget.firstDay.add(const Duration(days: 60)),
      copy: catchDatePickerCopy(context.l10n),
      title: context.l10n.hostProgramJourneyDay,
    );
    if (picked == null || !mounted) return;
    setState(() => _day = DateUtils.dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showCatchTimePicker(
      context: context,
      copy: catchTimePickerCopy(context.l10n),
      initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0),
      title: context.l10n.hostProgramJourneyTime,
    );
    if (picked == null || !mounted) return;
    setState(() => _time = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final journey = widget.journey;
    final day = _day == null ? '' : AppTimeFormatters.weekdayDayMonth(_day!);
    final time = _time == null
        ? ''
        : AppTimeFormatters.time(
            DateTime(2000, 1, 1, _time!.hour, _time!.minute),
          );
    final several = _guestIds.length > 1;
    final bags = CatchStepperField(
      key: const ValueKey<String>('host-program-journey-bags'),
      copy: copy,
      title: several
          ? l10n.hostProgramJourneyBagsEach
          : l10n.hostProgramJourneyBags,
      contractExemption: 'Pieces of luggage each guest brings.',
      value: _luggage,
      min: 0,
      max: 500,
      decreaseSemanticLabel: l10n.hostProgramJourneyBagsFewer,
      increaseSemanticLabel: l10n.hostProgramJourneyBagsMore,
      onChanged: (value) => setState(() => _luggage = value),
    );
    return CatchSheet.standard(
      key: const ValueKey<String>('host-program-journey-sheet'),
      title: journey?.guestDisplayName ?? l10n.hostProgramJourneyNew,
      pinFooter: true,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-program-journey-save'),
        label: l10n.hostProgramSave,
        role: CatchButtonEmphasis.commit,
        onPressed: _ready ? _save : null,
      ),
      child: CatchStack(
        children: [
          if (journey == null)
            HostProgramJourneyGuestsSection(
              guests: widget.guests,
              picked: _guestIds,
              onChanged: (guestId, picked) => setState(
                () =>
                    picked ? _guestIds.add(guestId) : _guestIds.remove(guestId),
              ),
            ),
          CatchSection(
            title: journey == null ? l10n.hostProgramJourneyDetails : null,
            dividers: CatchSectionPlacement.none,
            children: [
              CatchField.input(
                key: const ValueKey<String>('host-program-journey-flight'),
                copy: copy,
                title: l10n.hostProgramJourneyFlight,
                inputHint: l10n.hostProgramJourneyFlightHint,
                contractExemption:
                    'Checked against the flight designator before saving.',
                labelMode: CatchFieldLabelTextMode.optional,
                maxLength: 10,
                textCapitalization: TextCapitalization.characters,
                controller: _flight,
                errorText: _flightReady
                    ? null
                    : l10n.hostProgramJourneyFlightHelp,
                onChanged: (_) => setState(() {}),
              ),
              CatchFieldLanes.paired(
                values: [day, time],
                children: [
                  MergeSemantics(
                    child: CatchField.input(
                      key: ValueKey<String>('host-program-journey-day-$day'),
                      copy: copy,
                      title: l10n.hostProgramJourneyDay,
                      contractExemption: _pickedExemption,
                      initialValue: day,
                      inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                      onTap: () => unawaited(_pickDay()),
                    ),
                  ),
                  MergeSemantics(
                    child: CatchField.input(
                      key: ValueKey<String>('host-program-journey-time-$time'),
                      copy: copy,
                      title: l10n.hostProgramJourneyTime,
                      contractExemption: _pickedExemption,
                      initialValue: time,
                      inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                      onTap: () => unawaited(_pickTime()),
                    ),
                  ),
                ],
              ),
              CatchIndexRow(
                title: l10n.hostProgramJourneyInternational,
                subtitle: l10n.hostProgramJourneyInternationalHelp,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>(
                      'host-program-journey-international',
                    ),
                    value: _international,
                    semanticLabel: l10n.hostProgramJourneyInternational,
                    contractExemption: 'Allows longer to reach the curb.',
                    onChanged: (value) =>
                        setState(() => _international = value),
                  ),
                ),
                onTap: null,
              ),
            ],
          ),
          if (_sharesCar)
            CatchSection(
              title: l10n.hostProgramJourneyRoute,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchText(
                  l10n.hostProgramJourneySharesCar(
                    destination: journey!.destinationLabel,
                  ),
                  variant: CatchTextVariant.bodySmall,
                ),
                CatchButton(
                  key: const ValueKey<String>('host-program-journey-leave-car'),
                  label: l10n.hostProgramJourneyLeaveCar,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: () => Navigator.of(context).pop(
                    HostProgramJourneyDraft(
                      guestIds: [journey.guestId],
                      passengers: journey.passengers,
                      luggageUnits: journey.luggageUnits,
                      leaveCar: true,
                    ),
                  ),
                ),
              ],
            )
          else
            CatchSection(
              title: l10n.hostProgramJourneyRoute,
              dividers: CatchSectionPlacement.none,
              children: [
                if (widget.pickupPoints.isNotEmpty)
                  CatchField<String>.select(
                    key: const ValueKey<String>('host-program-journey-pickup'),
                    copy: copy,
                    title: l10n.hostProgramJourneyPickup,
                    contractExemption:
                        "Picks one of the program's pickup points.",
                    values: [
                      _elsewhere,
                      for (final point in widget.pickupPoints)
                        point.pickupPointId,
                    ],
                    value: _pickupPointId ?? _elsewhere,
                    itemLabelBuilder: (id) =>
                        widget.pickupPoints
                            .where((point) => point.pickupPointId == id)
                            .firstOrNull
                            ?.label ??
                        l10n.hostProgramJourneyNoPickup,
                    onChanged: (id) => setState(
                      () =>
                          _pickupPointId = id == null || id.isEmpty ? null : id,
                    ),
                  ),
                if (widget.hotels.isNotEmpty)
                  CatchField<String>.select(
                    key: const ValueKey<String>('host-program-journey-hotel'),
                    copy: copy,
                    title: l10n.hostProgramJourneyTo,
                    hintText: l10n.hostProgramJourneyToHint,
                    contractExemption: "Picks one of the program's hotels.",
                    values: [
                      for (final hotel in widget.hotels) hotel.hotelId,
                      _elsewhere,
                    ],
                    value: _hotelId,
                    itemLabelBuilder: (id) =>
                        widget.hotels
                            .where((hotel) => hotel.hotelId == id)
                            .firstOrNull
                            ?.name ??
                        l10n.hostProgramJourneyElsewhere,
                    onChanged: (id) => setState(() => _hotelId = id),
                  ),
                if (widget.hotels.isEmpty || _hotelId == _elsewhere)
                  CatchField.input(
                    key: const ValueKey<String>('host-program-journey-address'),
                    copy: copy,
                    title: l10n.hostProgramJourneyAddress,
                    contractExemption:
                        'Where the car goes when it is not a hotel.',
                    maxLength: 140,
                    textCapitalization: TextCapitalization.words,
                    controller: _destination,
                    onChanged: (_) => setState(() {}),
                  ),
              ],
            ),
          CatchSection(
            title: l10n.hostProgramJourneyCar,
            dividers: CatchSectionPlacement.none,
            children: [
              if (_canShare)
                CatchIndexRow(
                  title: l10n.hostProgramJourneyOneCar,
                  end: CatchRowEnd.control(
                    CatchToggleInput(
                      key: const ValueKey<String>(
                        'host-program-journey-one-car',
                      ),
                      value: _oneCar,
                      semanticLabel: l10n.hostProgramJourneyOneCar,
                      contractExemption: 'Keeps the guests picked in one car.',
                      onChanged: (value) => setState(() => _oneCar = value),
                    ),
                  ),
                  onTap: null,
                ),
              if (several)
                bags
              else
                CatchFieldLanes.paired(
                  values: ['$_passengers', '$_luggage'],
                  children: [
                    CatchStepperField(
                      key: const ValueKey<String>(
                        'host-program-journey-people',
                      ),
                      copy: copy,
                      title: l10n.hostProgramJourneyPeople,
                      contractExemption: 'How many travel on this journey.',
                      value: _passengers,
                      min: 1,
                      max: 200,
                      decreaseSemanticLabel: l10n.hostProgramJourneyPeopleFewer,
                      increaseSemanticLabel: l10n.hostProgramJourneyPeopleMore,
                      onChanged: (value) => setState(() => _passengers = value),
                    ),
                    bags,
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
