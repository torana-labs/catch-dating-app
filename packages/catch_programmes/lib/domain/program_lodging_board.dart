import 'package:catch_live/live.dart';

/// Presentation-only projection for one dated, immutable lodging proposal.
/// Parsing/authentication stays with the later generated callable adapter.
class ProgramLodgingBoardUnit {
  const ProgramLodgingBoardUnit({
    required this.inventoryId,
    required this.layerId,
    required this.layerLabel,
    required this.layoutUnit,
    required this.partyIds,
    this.provisional = false,
  });

  final String inventoryId;
  final String layerId;
  final String layerLabel;
  final EventSuccessLayoutUnit layoutUnit;
  final List<String> partyIds;
  final bool provisional;
}

class ProgramLodgingBoardParty {
  const ProgramLodgingBoardParty({
    required this.id,
    required this.label,
    this.locked = false,
    this.checkedIn = false,
  });

  final String id;
  final String label;
  final bool locked;
  final bool checkedIn;

  bool get canMove => !locked && !checkedIn;
}

class ProgramLodgingDestination {
  const ProgramLodgingDestination({
    required this.inventoryId,
    required this.allowed,
    required this.explanation,
  });

  final String inventoryId;
  final bool allowed;
  final String explanation;
}
