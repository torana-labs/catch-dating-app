import 'package:catch_ui/src/components/catch_empty_state.dart';
import 'package:catch_ui/src/components/catch_error_state.dart';
import 'package:flutter/foundation.dart';

/// Where the data behind a page stands: on its way, here, here with nothing in
/// it, or not to be had. Exactly one, so a page never shows two.
@immutable
sealed class CatchData<T> {
  const CatchData();

  /// Nothing to show yet.
  const factory CatchData.loading() = CatchDataLoading<T>;

  const factory CatchData.ready(T value) = CatchDataReady<T>;

  /// Read, and there is nothing in it: one sentence and one action.
  const factory CatchData.empty(CatchEmptyState state) = CatchDataEmpty<T>;

  /// The read failed, or what it was for is gone.
  const factory CatchData.failed(CatchErrorState state) = CatchDataFailed<T>;
}

final class CatchDataLoading<T> extends CatchData<T> {
  const CatchDataLoading();
}

final class CatchDataReady<T> extends CatchData<T> {
  const CatchDataReady(this.value);

  final T value;
}

final class CatchDataEmpty<T> extends CatchData<T> {
  const CatchDataEmpty(this.state);

  final CatchEmptyState state;
}

final class CatchDataFailed<T> extends CatchData<T> {
  const CatchDataFailed(this.state);

  final CatchErrorState state;
}
