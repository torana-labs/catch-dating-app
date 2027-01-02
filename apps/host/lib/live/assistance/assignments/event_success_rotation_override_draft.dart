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
  /// round, so whoever either of them was with is left on their own. The new
  /// pair takes the place of the old one: where a pair stands says which court
  /// it plays on.
  void pair(String uid, String? partner) {
    bool has(RotationOverridePairDraft pair, String? one) =>
        one != null && (pair.uidA == one || pair.uidB == one);
    var place = pairings.indexWhere((pair) => has(pair, uid));
    if (place < 0) place = pairings.indexWhere((pair) => has(pair, partner));
    if (partner != null) {
      final pair = RotationOverridePairDraft(uidA: uid, uidB: partner);
      if (place < 0) {
        pairings.add(pair);
      } else {
        pairings[place] = pair;
      }
    }
    pairings.removeWhere(
      (pair) =>
          (has(pair, uid) || has(pair, partner)) &&
          !(has(pair, uid) && has(pair, partner)),
    );
  }
}

final class RotationOverridePairDraft {
  const RotationOverridePairDraft({required this.uidA, required this.uidB});

  final String uidA;
  final String uidB;
}
