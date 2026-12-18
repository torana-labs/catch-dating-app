/// Runs [attempt] up to [attempts] times and returns its first result, or
/// null when every try throws. Before try n + 1 it waits [step] × n, so the
/// default waits 250 ms, then 500 ms.
///
/// For a best-effort read that may briefly fail while the backend converges,
/// where the caller has a fallback and the user should not see the failure.
Future<T?> retryOrNull<T>(
  Future<T> Function() attempt, {
  int attempts = 3,
  Duration step = const Duration(milliseconds: 250),
}) async {
  for (var index = 0; index < attempts; index += 1) {
    try {
      return await attempt();
    } on Object {
      if (index < attempts - 1) await Future<void>.delayed(step * (index + 1));
    }
  }
  return null;
}
