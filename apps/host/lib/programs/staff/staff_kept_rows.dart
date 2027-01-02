/// Keeps the rows of a staff page where they were first shown.
///
/// Staff tap these lists in a hurry, and the lists change by themselves: a
/// guest another door let in leaves it, a landed party moves up. Neither may
/// move a row under a finger, so a row stays in its list and its place, with
/// its new state, until the person asks for the list again ([clear]).
class StaffKeptRows<P extends Object> {
  final _places = <String, P>{};
  var _asked = true;

  /// Every row shown so far with its list, or as it was, in the order it came.
  Map<String, P> get places => Map.unmodifiable(_places);

  /// The rows that belong in a list now. The ones not seen before go last, or
  /// with [join] false wait until the list is asked for: at its end they would
  /// push the buttons of the list below.
  void show(Map<String, P> rows, {bool join = true}) {
    if (!join && !_asked) return;
    _asked = false;
    for (final MapEntry(:key, :value) in rows.entries) {
      _places.putIfAbsent(key, () => value);
    }
  }

  void clear() {
    _places.clear();
    _asked = true;
  }
}
