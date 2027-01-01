import 'package:catch_live/domain/event_success_assignment.dart';

List<RotationOverrideRoundDraft> eventSuccessRotationOverrideDrafts(
  List<EventSuccessAssignment> assignments,
) {
  final pairsByRound = <int, Map<String, RotationOverridePairDraft>>{};
  for (final assignment in assignments) {
    for (final slot in assignment.rotationSlots) {
      final pairUids = [assignment.uid, slot.peerUid]..sort();
      final key = pairUids.join('__');
      pairsByRound
          .putIfAbsent(slot.roundIndex, () => {})
          .putIfAbsent(
            key,
            () => RotationOverridePairDraft(
              uidA: pairUids.first,
              uidB: pairUids.last,
            ),
          );
    }
  }
  final entries = pairsByRound.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  return [
    for (final entry in entries)
      RotationOverrideRoundDraft(
        roundIndex: entry.key,
        pairings: entry.value.values.toList(),
      ),
  ];
}

final class RotationOverrideRoundDraft {
  RotationOverrideRoundDraft({
    required this.roundIndex,
    required this.pairings,
  });

  final int roundIndex;
  final List<RotationOverridePairDraft> pairings;

  /// Who [uid] is paired with, if anyone.
  String? partnerOf(String uid) {
    for (final pair in pairings) {
      if (pair.uidA == uid) return pair.uidB;
      if (pair.uidB == uid) return pair.uidA;
    }
    return null;
  }

  /// Pairs [uid] with [partner], or with nobody. A guest is in one pair a
  /// round, so whoever either of them was with is left on their own.
  void pair(String uid, String? partner) {
    pairings.removeWhere(
      (pair) =>
          [pair.uidA, pair.uidB].any((one) => one == uid || one == partner),
    );
    if (partner != null) {
      pairings.add(RotationOverridePairDraft(uidA: uid, uidB: partner));
    }
  }
}

final class RotationOverridePairDraft {
  const RotationOverridePairDraft({required this.uidA, required this.uidB});

  final String uidA;
  final String uidB;
}
