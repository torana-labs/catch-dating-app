import 'dart:math';

import 'package:catch_host_app/programs/planner/lodging/program_lodging_sheet_save.dart';
import 'package:catch_host_app/programs/planner/lodging/widgets/program_lodging_demand_sheet.dart';
import 'package:catch_host_app/programs/planner/lodging/widgets/program_lodging_group_sheet.dart';
import 'package:catch_host_app/programs/planner/lodging/widgets/program_lodging_party_sheet.dart';
import 'package:catch_host_app/programs/planner/lodging/widgets/program_lodging_room_sheet.dart';
import 'package:catch_host_app/programs/planner/lodging/widgets/program_lodging_stay_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_programmes/domain/program_lodging_setup.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef _Row = Map<Object?, Object?>;

/// The stay planner's private lodging setup, staged in a local draft.
///
/// Lists of who needs a room, who shares one, the rooms the hotels gave, which
/// groups are inside others, and guests who already have a room. A row opens
/// its sheet, whose answer changes the draft only. Save setup and plan rooms
/// hands the draft and the kept stays to [onSave], which runs
/// `manageProgramLodging` `setup`. Dates are resolved on the program calendar
/// through [resolveDates], never the phone's. It reads no provider, and no
/// invitation household creates a sharing party.
class HostProgramLodgingSetupScreen extends StatefulWidget {
  const HostProgramLodgingSetupScreen({
    super.key,
    required this.onClose,
    required this.initial,
    required this.resolveDates,
    required this.onSave,
  });

  /// Leaves the draft as it is.
  final VoidCallback onClose;
  final ProgramLodgingDraft initial;
  final Future<({int startsAtMillis, int endsAtMillis})> Function(
    String arrival,
    String departure,
  )
  resolveDates;
  final Future<void> Function(
    ProgramLodgingDraft draft,
    List<Map<String, Object?>> adoptions,
  )
  onSave;

  @override
  State<HostProgramLodgingSetupScreen> createState() =>
      _HostProgramLodgingSetupScreenState();
}

class _HostProgramLodgingSetupScreenState
    extends State<HostProgramLodgingSetupScreen> {
  late ProgramLodgingDraft _draft = widget.initial;
  late final _calendarDates = Map<String, String>.from(
    requiredMap(_draft.catalog.json['calendarDates'], 'calendar dates'),
  );

  /// The stays that keep their room, by stay.
  final _adoptions = <String, Map<String, Object?>>{};
  bool _saving = false;
  Object? _error;

  ProgramLodgingCatalog get _catalog => _draft.catalog;

  String _newId() =>
      'lodging_${List.generate(4, (_) => Random.secure().nextInt(1 << 32).toRadixString(16).padLeft(8, '0')).join()}';

  /// Any change to the draft asks again which stays keep their room.
  void _change(ProgramLodgingDraft draft) => setState(() {
    _draft = draft;
    _adoptions.clear();
    _error = null;
  });

  Map<String, String> _labels(String key) => {
    for (final row in _catalog.rows(key))
      requiredString(row, 'id'): requiredString(row, 'label'),
  };

  String _name(String guestId) =>
      _catalog.row('guests', guestId)['label']! as String;

  String _names(_Row party) =>
      stringList(party['guestIds']).map(_name).join(', ');

  /// The hotel's number for a booked room, which may still be to come.
  String? _roomNumber(String inventoryId) =>
      _draft
              .rows('labels')
              .singleWhere(
                (row) => row['inventoryId'] == inventoryId,
              )['roomLabel']
          as String?;

  String _roomName(String inventoryId) =>
      _roomNumber(inventoryId) ?? context.l10n.hostProgramLodgingProvisional;

  Map<String, String> get _rooms => {
    for (final unit in _draft.rows('inventory'))
      if (requiredString(unit, 'id') case final id) id: _roomName(id),
  };

  String _date(int millis) =>
      _calendarDates[millis.toString()] ??
      (throw const FormatException('Refresh the program calendar dates.'));

  ({String arrival, String departure}) _dates(_Row row) => (
    arrival: _date(requiredInt(row, 'startsAtMillis')),
    departure: _date(requiredInt(row, 'endsAtMillis')),
  );

  bool _checkedIn(String guestId) => _catalog
      .rows('activeStays')
      .any(
        (stay) => stay['guestId'] == guestId && stay['status'] == 'checkedIn',
      );

  /// The sheet that is open, which closes with the page: it shows the guests
  /// of a draft that is gone by then.
  ModalRoute<Object?>? _sheet;

  Future<void> _open(Widget sheet) => showCatchBottomSheet<void>(
    context: context,
    builder: (context) {
      _sheet = ModalRoute.of(context);
      return sheet;
    },
  ).whenComplete(() => _sheet = null);

  @override
  void dispose() {
    final sheet = _sheet;
    final navigator = sheet?.navigator;
    if (sheet != null && navigator != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!sheet.isActive) return;
        // A date picker may stand on the sheet.
        navigator
          ..popUntil((route) => route == sheet)
          ..pop();
      });
    }
    super.dispose();
  }

  Future<void> _openDemand([_Row? row]) {
    final id = row == null ? null : requiredString(row, 'guestId');
    final taken = {
      for (final demand in _draft.rows('demand')) demand['guestId'],
    };
    final sharing = _draft
        .rows('parties')
        .any((party) => stringList(party['guestIds']).contains(id));
    return _open(
      ProgramLodgingDemandSheet(
        guests: {
          for (final MapEntry(:key, :value) in _labels('guests').entries)
            if (key == id || !taken.contains(key)) key: value,
        },
        near: switch (_catalog.rows('contracts').firstOrNull) {
          final contract? => _catalog.calendarDate(
            requiredInt(contract, 'startsAtMillis'),
          ),
          null => null,
        },
        datesOf: (guestId) => switch (_staysOf(guestId)) {
          [final stay] => _dates(stay),
          _ => null,
        },
        demand: row == null
            ? null
            : (
                guestId: id!,
                arrival: _dates(row).arrival,
                departure: _dates(row).departure,
                beds: requiredInt(row, 'beds'),
                features: stringList(row['requiredFeatures']),
              ),
        onSave: _saveDemand,
        onRemove: row == null || sharing || _checkedIn(id!)
            ? null
            : () async => _change(_draft.withoutDemand(id)),
      ),
    );
  }

  List<_Row> _staysOf(String guestId) => [
    for (final stay in _catalog.rows('activeStays'))
      if (stay['guestId'] == guestId &&
          stay['startsAtMillis'] != null &&
          stay['endsAtMillis'] != null)
        stay,
  ];

  Future<void> _saveDemand(ProgramLodgingDemand demand) async {
    // Dates nobody changed keep their exact times, so a stay that is there
    // still matches. Others go through the program's own calendar.
    final known = [
      for (final row in _draft.rows('demand'))
        if (row['guestId'] == demand.guestId) row,
      ..._staysOf(demand.guestId),
    ].firstOrNull;
    final same =
        known != null &&
        _dates(known) == (arrival: demand.arrival, departure: demand.departure);
    final dates = same
        ? (
            startsAtMillis: requiredInt(known, 'startsAtMillis'),
            endsAtMillis: requiredInt(known, 'endsAtMillis'),
          )
        : await widget.resolveDates(demand.arrival, demand.departure);
    if (!mounted) return;
    _calendarDates['${dates.startsAtMillis}'] = demand.arrival;
    _calendarDates['${dates.endsAtMillis}'] = demand.departure;
    _change(
      _draft.withDemand(
        guestId: demand.guestId,
        startsAtMillis: dates.startsAtMillis,
        endsAtMillis: dates.endsAtMillis,
        beds: demand.beds,
        requiredFeatures: demand.features,
      ),
    );
  }

  /// Guests who need a room and share none yet, or are in group [partyId].
  Map<String, String> _free([String? partyId]) {
    final elsewhere = {
      for (final party in _draft.rows('parties'))
        if (party['id'] != partyId) ...stringList(party['guestIds']),
    };
    return {
      for (final demand in _draft.rows('demand'))
        if (requiredString(demand, 'guestId') case final guestId
            when !elsewhere.contains(guestId))
          guestId: _name(guestId),
    };
  }

  Future<void> _openParty([_Row? row]) {
    final id = row == null ? null : requiredString(row, 'id');
    final guestIds = row == null
        ? const <String>[]
        : stringList(row['guestIds']);
    final pin = row?['pin'] as Map?;
    return _open(
      ProgramLodgingPartySheet(
        guests: _free(id),
        hotels: _labels('hotels'),
        rooms: _rooms,
        party: row == null
            ? null
            : (
                guestIds: guestIds.toSet(),
                confirmed: row['confirmed'] == true,
                priority: requiredInt(row, 'priority'),
                roomType: row['requiredRoomType'] as String? ?? '',
                hotelId: pin?['hotelId'] as String?,
                inventoryId: pin?['inventoryId'] as String?,
                zone: pin?['zoneId'] as String? ?? '',
              ),
        onSave: (party) async {
          final pin = <String, Object?>{
            'hotelId': ?party.hotelId,
            'inventoryId': ?party.inventoryId,
            if (party.zone.isNotEmpty) 'zoneId': party.zone,
          };
          _change(
            _draft.withParty(
              id: id ?? _newId(),
              guestIds: party.guestIds.toList(),
              confirmed: party.confirmed,
              priority: party.priority,
              requiredRoomType: _orNull(party.roomType),
              pin: pin.isEmpty ? null : pin,
            ),
          );
        },
        onRemove: id == null || guestIds.any(_checkedIn)
            ? null
            : () async => _change(_draft.withoutParty(id)),
      ),
    );
  }

  static String? _orNull(String text) => text.isEmpty ? null : text;

  Future<void> _openRoom([_Row? row]) {
    final id = row == null ? null : requiredString(row, 'id');
    final physicalRoomId = row?['physicalRoomId'] as String?;
    final facts = row == null
        ? null
        : physicalRoomId == null
        ? requiredMap(row['provisional'], 'provisional room')
        : _draft.rows('rooms').singleWhere((r) => r['id'] == physicalRoomId);
    final availability = row == null
        ? const <_Row>[]
        : mapList(row['availability'], 'availability');
    final needed =
        _catalog
            .rows('activeStays')
            .any((stay) => stay['lodgingInventoryId'] == id) ||
        _draft
            .rows('parties')
            .any((party) => (party['pin'] as Map?)?['inventoryId'] == id);
    return _open(
      ProgramLodgingRoomSheet(
        contracts: {
          for (final contract in _catalog.rows('contracts'))
            requiredString(contract, 'id'): (
              label: requiredString(contract, 'label'),
              maxOccupants: requiredInt(contract, 'maxOccupantsPerRoom'),
              arrival: _catalog.calendarDate(
                requiredInt(contract, 'startsAtMillis'),
              ),
              departure: _catalog.calendarDate(
                requiredInt(contract, 'endsAtMillis'),
              ),
            ),
        },
        parts: {
          for (final unit in _draft.rows('inventory'))
            if (unit['physicalRoomId'] case final String part
                when part != physicalRoomId)
              part: _roomName(requiredString(unit, 'id')),
        },
        room: facts == null
            ? null
            : (
                contractId: requiredString(row!, 'contractId'),
                zone: requiredString(facts, 'zoneId'),
                building: facts['building'] as String? ?? '',
                floor: facts['floor'] as String? ?? '',
                wing: facts['wing'] as String? ?? '',
                label: _roomNumber(id!) ?? '',
                roomType: requiredString(facts, 'roomType'),
                beds: requiredInt(facts, 'beds'),
                occupants: requiredInt(facts, 'maxOccupants'),
                features: stringList(facts['verifiedFeatures']),
                partIds: {
                  if (physicalRoomId != null)
                    for (final part in stringList(facts['resourceIds']))
                      if (part != physicalRoomId) part,
                },
                arrival: requiredString(availability.first, 'arrival'),
                departure: requiredString(availability.first, 'departure'),
              ),
        onSave: (room) async => _change(
          _draft.withInventory(
            id: id ?? _newId(),
            contractId: room.contractId,
            physicalRoomId: room.label.isEmpty
                ? null
                : physicalRoomId ?? _newId(),
            roomLabel: _orNull(room.label),
            zoneId: room.zone,
            roomType: room.roomType,
            beds: room.beds,
            maxOccupants: room.occupants,
            building: _orNull(room.building),
            floor: _orNull(room.floor),
            wing: _orNull(room.wing),
            verifiedFeatures: room.features,
            resourceIds: room.partIds.toList(),
            position: switch (facts?['position']) {
              final Map position when physicalRoomId != null =>
                Map<String, Object?>.from(position),
              _ => null,
            },
            availability: [
              {'arrival': room.arrival, 'departure': room.departure},
              for (final window in availability.skip(1))
                Map<String, Object?>.from(window),
            ],
          ),
        ),
        onRemove: id == null || needed
            ? null
            : () async => _change(_draft.withoutInventory(id)),
      ),
    );
  }

  Set<String> _parentsOf(String groupId) => {
    for (final row in _draft.rows('groupParents'))
      if (row['id'] == groupId) ...stringList(row['parentIds']),
  };

  Future<void> _openGroup(String id, Map<String, String> groups) => _open(
    ProgramLodgingGroupSheet(
      name: groups[id]!,
      groups: {
        for (final MapEntry(:key, :value) in groups.entries)
          if (key != id) key: value,
      },
      parentIds: _parentsOf(id),
      onSave: (parentIds) async =>
          _change(_draft.withGroupParents(id, parentIds.toList())),
    ),
  );

  Future<void> _openStay(_Row stay) {
    final id = requiredString(stay, 'id');
    final guestId = requiredString(stay, 'guestId');
    return _open(
      ProgramLodgingStaySheet(
        name: _name(guestId),
        parties: {
          for (final party in _draft.rows('parties'))
            if (stringList(party['guestIds']).contains(guestId))
              requiredString(party, 'id'): _names(party),
        },
        rooms: _rooms,
        onSave: (partyId, inventoryId) async {
          final adoption = _draft.adoption(
            stayId: id,
            partyId: partyId,
            inventoryId: inventoryId,
          );
          setState(() => _adoptions[id] = adoption);
        },
      ),
    );
  }

  bool _settled(_Row stay) =>
      (stay['lodgingPartyId'] != null && stay['lodgingInventoryId'] != null) ||
      _adoptions.containsKey(stay['id']);

  bool get _ready {
    final demand = _draft.rows('demand');
    final parties = _draft.rows('parties');
    return demand.isNotEmpty &&
        _draft.rows('inventory').isNotEmpty &&
        parties.isNotEmpty &&
        parties.every((party) => party['confirmed'] == true) &&
        demand.every(
          (row) => parties.any(
            (party) => stringList(party['guestIds']).contains(row['guestId']),
          ),
        ) &&
        _catalog.rows('activeStays').every(_settled);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostProgramLodgingSetupScreenState._save:await:widget.onSave watch CAT156 -- The screen's commands own the write. The page keeps the draft it edits, its busy flag and why the last save failed, said over Save.
      await widget.onSave(_draft, _adoptions.values.toList(growable: false));
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final groups = _labels('groups');
    final stays = _catalog.rows('activeStays');
    return CatchScreen(
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        back: CatchTopBarBack(
          label: l10n.coreCatchAdaptiveDialogVisiblecopyCancel,
          close: true,
          onPressed: widget.onClose,
        ),
        kicker: l10n.hostProgramLodgingTitle,
        title: l10n.hostProgramLodgingSetup,
      ),
      body: CatchPageBody.sections(lane: CatchPageBodySize.reading, [
        CatchSection(
          title: l10n.hostProgramLodgingDemand,
          action: CatchSectionAction(
            label: l10n.hostProgramLodgingAddGuest,
            onPressed: _openDemand,
          ),
          empty: l10n.hostProgramLodgingDemandEmpty,
          children: [
            for (final row in _draft.rows('demand'))
              CatchPersonRow(
                key: ValueKey<String>(
                  'host-programme-lodging-demand-${row['guestId']}',
                ),
                name: _name(requiredString(row, 'guestId')),
                support: [
                  l10n.hostProgramLodgingStayDates(
                    arrival: programLodgingDay(_dates(row).arrival),
                    departure: programLodgingDay(_dates(row).departure),
                  ),
                  l10n.hostProgramLodgingBedCount(
                    count: requiredInt(row, 'beds'),
                  ),
                ].join(' · '),
                onTap: () => _openDemand(row),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramLodgingParties,
          action: _free().isEmpty
              ? null
              : CatchSectionAction(
                  label: l10n.hostProgramLodgingAddSharing,
                  onPressed: _openParty,
                ),
          empty: l10n.hostProgramLodgingPartiesEmpty,
          children: [
            for (final row in _draft.rows('parties'))
              CatchLinkRow(
                key: ValueKey<String>(
                  'host-programme-lodging-sharing-${row['id']}',
                ),
                title: _names(row),
                support: row['confirmed'] == true
                    ? null
                    : l10n.hostProgramLodgingNotConfirmed,
                onTap: () => _openParty(row),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramLodgingInventory,
          action: CatchSectionAction(
            label: l10n.hostProgramLodgingAddRoom,
            onPressed: _openRoom,
          ),
          empty: l10n.hostProgramLodgingInventoryEmpty,
          children: [
            for (final row in _draft.rows('inventory'))
              CatchLinkRow(
                key: ValueKey<String>(
                  'host-programme-lodging-booked-${row['id']}',
                ),
                title: _roomName(requiredString(row, 'id')),
                support:
                    _catalog.row(
                          'contracts',
                          requiredString(row, 'contractId'),
                        )['label']
                        as String?,
                onTap: () => _openRoom(row),
              ),
          ],
        ),
        if (stays.isNotEmpty)
          CatchSection(
            title: l10n.hostProgramLodgingAdoptions,
            children: [
              for (final stay in stays)
                CatchLinkRow(
                  key: ValueKey<String>(
                    'host-programme-lodging-stay-${stay['id']}',
                  ),
                  title: _name(requiredString(stay, 'guestId')),
                  support: stay['roomLabel'] as String?,
                  value: _settled(stay)
                      ? l10n.hostProgramLodgingVerified
                      : null,
                  onTap: () => _openStay(stay),
                ),
            ],
          ),
        if (groups.length > 1)
          CatchSection(
            title: l10n.hostProgramLodgingNesting,
            children: [
              for (final MapEntry(:key, :value) in groups.entries)
                CatchLinkRow(
                  title: value,
                  support: switch (_parentsOf(key)) {
                    final parents when parents.isNotEmpty =>
                      l10n.hostProgramLodgingPartOf(
                        groups: [
                          for (final parent in parents)
                            groups[parent] ?? parent,
                        ].join(', '),
                      ),
                    _ => null,
                  },
                  onTap: () => _openGroup(key, groups),
                ),
            ],
          ),
      ]),
      dock: CatchDock(
        header: switch (_error) {
          final error? => CatchNotice.inline(
            key: const ValueKey<String>('host-programme-lodging-setup-error'),
            tone: CatchNoticeTone.danger,
            body: appErrorMessage(
              error,
              l10n: l10n,
              context: AppErrorContext.event,
            ),
          ),
          null when !_ready => CatchText(
            l10n.hostProgramLodgingSaveHint,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          null => null,
        },
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-lodging-setup-save'),
          label: l10n.hostProgramLodgingSaveSetup,
          loading: _saving,
          onPressed: _ready ? _save : null,
        ),
      ),
    );
  }
}
