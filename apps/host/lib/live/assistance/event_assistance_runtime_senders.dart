import 'dart:async';

import 'package:catch_host_app/live/assistance/event_assistance_runtime_provider.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_live/data/event_assistance_runtime_repository.dart';
import 'package:catch_live/domain/event_assistance_runtime_sender.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_runtime_senders.g.dart';

/// The senders of one reviewed event and account, in the server's order.
final class AssistanceRuntimeSenderDirectory {
  AssistanceRuntimeSenderDirectory._(
    this.review, {
    required List<AssistanceRuntimeSenderChoice> choices,
    this.loading = false,
    this.error,
    this.needsRefresh = false,
  }) : choices = List.unmodifiable(choices);
  final AssistanceRuntimeSession review;
  final List<AssistanceRuntimeSenderChoice> choices;

  /// The listened automation carries no senders: they are being read from
  /// their own callable.
  final bool loading;
  final Object? error;
  final bool needsRefresh;
  bool _current = true;
  bool get isCurrent =>
      _current && review.isCurrent && !needsRefresh && !loading;

  List<AssistanceRuntimeSenderChoice> requireReview(
    AssistanceRuntimeSession expected,
  ) {
    if (!isCurrent || !identical(review, expected)) {
      throw const ValidationException('Reload the event sender choices.');
    }
    return choices;
  }
}

@riverpod
class EventAssistanceRuntimeSenders extends _$EventAssistanceRuntimeSenders {
  int _epoch = 0;
  AssistanceRuntimeSenderDirectory? _active;
  @override
  AssistanceRuntimeSenderDirectory build(AssistanceRuntimeSession review) {
    _epoch++;
    final page = ref.watch(eventAssistanceRuntimeProvider(review.view.scope));
    final pageState = catchAsyncStateFromAsyncValue(page);
    final current =
        pageState.isSettledData &&
        identical(pageState.value, review) &&
        review.isCurrent;
    final setup = review.view.senderSetup;
    final load = current && setup == null;
    _active?._current = false;
    final directory = _active = AssistanceRuntimeSenderDirectory._(
      review,
      choices: current ? setup?.choices ?? [] : [],
      loading: load,
      needsRefresh: !current,
      error: pageState.error,
    );
    ref.onDispose(() {
      _epoch++;
      _active?._current = false;
    });
    if (load) {
      final epoch = _epoch;
      // State cannot change while it is being built.
      scheduleMicrotask(() => unawaited(_load(epoch)));
    }
    return directory;
  }

  void _publish(AssistanceRuntimeSenderDirectory next) {
    state._current = false;
    _active = next;
    state = next;
  }

  Future<void> _load(int epoch) async {
    if (!ref.mounted || epoch != _epoch) return;
    try {
      requireLiveAccount(ref, review.account, runtimeReviewSessionChanged);
      final page = await ref
          .read(eventAssistanceRuntimeCommandsProvider)
          .fetchSenderPage(review.view.scope, cursors: const {});
      if (!ref.mounted || epoch != _epoch) return;
      requireLiveAccount(ref, review.account, runtimeReviewSessionChanged);
      final base = review.view;
      // Status and the configure window are evaluated by different clocks
      // in the listened view and the callable; the reviewed automation is
      // the same while its identity and revision are.
      if (!review.isCurrent ||
          page.scope != base.scope ||
          page.revision != base.revision ||
          page.sourceHash != base.sourceHash ||
          page.eventEnd != base.eventEnd ||
          page.senderSetup == null) {
        throw const ValidationException('Event settings changed. Reload them.');
      }
      final choices = page.senderSetup!.choices;
      if (choices.any((choice) => choice.scope != base.scope)) {
        throw const FormatException('Sender belongs to another event.');
      }
      _publish(AssistanceRuntimeSenderDirectory._(review, choices: choices));
    } catch (error) {
      if (!ref.mounted || epoch != _epoch) return;
      _publish(
        AssistanceRuntimeSenderDirectory._(
          review,
          choices: [],
          needsRefresh: true,
          error: error,
        ),
      );
    }
  }
}
