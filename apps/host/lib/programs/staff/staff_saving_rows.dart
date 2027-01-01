/// The rows of a staff page whose last tap is being saved.
///
/// A row says so until the page's own read shows the change, and not only until
/// the server took it: in between, its old button would be back for a moment.
class StaffSavingRows {
  final _rows = <String, ({Object? before, DateTime? savedAt})>{};

  /// How long a saved row waits for the read: a change that came to nothing
  /// never shows in it.
  static const _patienceSeconds = 10;

  Set<String> get ids => _rows.keys.toSet();

  /// Starts saving row [id], which looked like [before] as it was tapped; false
  /// while its last tap is still being saved.
  bool start(String id, Object? before) {
    if (_rows.containsKey(id)) return false;
    _rows[id] = (before: before, savedAt: null);
    return true;
  }

  void finish(String id, {required bool saved}) {
    final row = _rows.remove(id);
    if (saved && row != null) {
      _rows[id] = (before: row.before, savedAt: DateTime.now());
    }
  }

  /// Lets go of the saved rows that no longer look as they did; [look] is null
  /// for a row the page doesn't have.
  void settle(Object? Function(String id) look) {
    final now = DateTime.now();
    _rows.removeWhere((id, row) {
      final savedAt = row.savedAt;
      if (savedAt == null) return false;
      final looks = look(id);
      return looks == null ||
          looks != row.before ||
          now.difference(savedAt).inSeconds > _patienceSeconds;
    });
  }
}
