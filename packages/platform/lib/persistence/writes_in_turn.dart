/// Sends one write after another, so a write never reports the result of
/// another: one that is asked for while another is on its way waits for it,
/// whatever comes of it. The same one asked for twice in a row is sent once.
///
/// The rule for every save in the apps: the same request again shares the
/// result, another one waits its turn, and a control never looks pressable
/// while it ignores the press.
class WritesInTurn<T> {
  /// The write asked for last, until it is done: what it was, and its result.
  ({Object action, Future<T> result})? _newest;

  /// Runs [write] when its turn comes. [action] says what it does, with every
  /// value it sends: an equal one still waiting or on its way is shared.
  Future<T> run(Future<T> Function() write, {required Object action}) {
    final before = _newest;
    if (before != null && before.action == action) return before.result;

    final result = before == null
        ? Future<T>.sync(write)
        : before.result.then<T>(
            (_) => write(),
            onError: (Object _, StackTrace _) => write(),
          );
    _newest = (action: action, result: result);
    void done() {
      if (identical(_newest?.result, result)) _newest = null;
    }

    result.then<void>(
      (_) => done(),
      onError: (Object _, StackTrace _) => done(),
    );
    return result;
  }
}
