import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'pile_failure_controller.g.dart';

/// A move that was not saved: whose it was, and why.
typedef HostPileFailure = ({Set<String> ids, Object error});

/// The last move on [list] that failed, such as one form's or one event's. It
/// stays over the person it is about until the next move.
@riverpod
class HostPileFailureController extends _$HostPileFailureController {
  @override
  HostPileFailure? build(Object list) => null;

  void failed(Iterable<String> ids, Object error) =>
      state = (ids: ids.toSet(), error: error);

  void clear() => state = null;
}
