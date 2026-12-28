// Reads that tool/architecture/check_async_value_reads.dart must classify.
// The scanner tests name each read by the variable it reads.
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Stands in for riverpod_annotation's `@riverpod`, which would need a
/// generated part in a fixture.
const riverpod = _ProviderMarker();

class _ProviderMarker {
  const _ProviderMarker();
}

@riverpod
int composedCount(AsyncValue<List<int>> collapsedRead, AsyncData<int> settled) {
  final converted = catchAsyncStateFromAsyncValue(collapsedRead);
  final fromState = converted.value?.length ?? 0;
  return (collapsedRead.value?.length ?? 0) + settled.value + fromState;
}

int helperOutsideComposition(AsyncValue<int> actionRead) =>
    actionRead.value ?? 0;

int? helperThatWatches(Ref ref, ProviderListenable<AsyncValue<int>> watched) =>
    ref.watch(watched).value;

final liveNumbers = StreamProvider.autoDispose<int>((ref) => Stream.value(1));
final oneNumber = FutureProvider.autoDispose<int>((ref) async => 1);

/// A stream read once without a listener fails; a request finishes, and
/// watching holds the stream.
Future<List<int>> readsOnce(Ref ref) async => [
  await ref.read(liveNumbers.future),
  await ref.read(oneNumber.future),
  await ref.watch(liveNumbers.future),
];

class FixtureView extends StatelessWidget {
  const FixtureView({
    super.key,
    required this.widgetRead,
    required this.notifier,
    required this.state,
  });

  final AsyncValue<String> widgetRead;
  final ValueNotifier<String> notifier;
  final CatchAsyncState<String> state;

  @override
  Widget build(BuildContext context) =>
      Text('${widgetRead.asData?.value} ${notifier.value} ${state.value}');

  String onTap() => widgetRead.requireValue;
}

class FixtureListeners extends StatelessWidget {
  const FixtureListeners({
    super.key,
    required this.listenRead,
    required this.handlerRead,
    required this.mappedRead,
  });

  final AsyncValue<int> listenRead;
  final AsyncValue<int> handlerRead;
  final AsyncValue<List<int>> mappedRead;

  void listen(void Function(AsyncValue<int>) listener) {}

  @override
  Widget build(BuildContext context) {
    listen((next) => listenRead.value);
    return GestureDetector(
      onTap: () => handlerRead.value,
      child: Text([1].map((item) => mappedRead.value?.length ?? item).join()),
    );
  }
}
