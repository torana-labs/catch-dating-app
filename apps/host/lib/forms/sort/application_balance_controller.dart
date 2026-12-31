import 'dart:async';

import 'package:catch_forms/data/host_application_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'application_balance_controller.g.dart';

/// Everyone the count beside one form's piles covers, read when the page
/// opens and again when people come or go. The answers stay on this page:
/// the server keeps no copy of them for counting.
@riverpod
class HostApplicationBalanceController
    extends _$HostApplicationBalanceController {
  Set<String>? _waiting;

  @override
  Future<HostApplicationBalanceRead> build({
    required String organizerId,
    required String formId,
  }) => ref
      .watch(hostApplicationRepositoryProvider)
      .applicationBalance(organizerId: organizerId, formId: formId);

  /// The people waiting now, by application. Someone new, answered or gone
  /// since the last read counts differently, so it reads again.
  void follow(Set<String> waiting) {
    final before = _waiting;
    _waiting = waiting;
    if (before == null ||
        before.length == waiting.length && before.containsAll(waiting)) {
      return;
    }
    ref.invalidateSelf();
  }

  void retry() => ref.invalidateSelf();

  /// Counts by [balance] from now on, for the whole team; null counts by
  /// nothing. Fails without changing what is on show.
  Future<void> choose(HostApplicationBalance? balance) async {
    final read = await ref
        .read(hostApplicationRepositoryProvider)
        .chooseApplicationBalance(
          organizerId: organizerId,
          formId: formId,
          balance: balance,
        );
    if (ref.mounted) state = AsyncData(read);
  }
}
