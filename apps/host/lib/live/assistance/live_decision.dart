import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// What the host looked at before deciding, for one sign-in.
abstract class LiveReview {
  const LiveReview();
  AuthenticatedSession get account;

  /// Whether this is still the newest version.
  bool get isCurrent;

  /// Whether it leaves the host a choice.
  bool get canDecide => true;

  /// Whether the next version can be asked for once a decision is saved.
  bool get reloadsAfterSave => false;
}

/// One view of a live read. The next delivery retires it.
abstract class LiveViewReview<V> extends LiveReview {
  LiveViewReview(this.account, this.view);
  @override
  final AuthenticatedSession account;
  final V view;
  bool _current = true;
  @override
  bool get isCurrent => _current;
  void retire() => _current = false;
}

sealed class LiveDecisionState<
  R extends LiveReview,
  C extends Object,
  T extends Object
> {
  const LiveDecisionState();
  bool get canDismiss => true;

  /// The open review, if there is one.
  LiveDecisionForm<R, C, T>? get form => null;

  /// Why nothing can be decided: nobody is signed in, or that is not known.
  Object? get unavailable => null;
}

final class LiveDecisionIdle<
  R extends LiveReview,
  C extends Object,
  T extends Object
>
    extends LiveDecisionState<R, C, T> {
  const LiveDecisionIdle();
}

final class LiveDecisionUnavailable<
  R extends LiveReview,
  C extends Object,
  T extends Object
>
    extends LiveDecisionState<R, C, T> {
  const LiveDecisionUnavailable(this.unavailable);
  @override
  final Object unavailable;
}

final class LiveDecisionForm<
  R extends LiveReview,
  C extends Object,
  T extends Object
>
    extends LiveDecisionState<R, C, T> {
  const LiveDecisionForm._(
    this.review, {
    this.phase = EventAssistancePhase.ready,
    this.change,
    this.result,
    this.error,
  });
  final R review;
  final EventAssistancePhase phase;
  final C? change;
  final T? result;
  final Object? error;

  @override
  LiveDecisionForm<R, C, T> get form => this;
  @override
  bool get canDismiss => phase != EventAssistancePhase.submitting;
  bool get canSelect => phase == EventAssistancePhase.ready && review.canDecide;
  bool get canSubmit => canSelect && change != null && error == null;
  bool get canRetry => phase == EventAssistancePhase.retryRequired;
  bool get canReload => switch (phase) {
    EventAssistancePhase.ready || EventAssistancePhase.refreshRequired => true,
    EventAssistancePhase.saved => review.reloadsAfterSave,
    EventAssistancePhase.submitting ||
    EventAssistancePhase.retryRequired => false,
  };
}

/// What a controller says when a step is not possible.
final class LiveDecisionWords {
  const LiveDecisionWords({
    required this.sessionChanged,
    required this.other,
    required this.stale,
    required this.nothingChosen,
    required this.nothingToRetry,
  });
  final AppException sessionChanged;

  /// The review is about something else than this controller.
  final String other;

  /// The review is not the newest one.
  final String stale;
  final String nothingChosen;
  final String nothingToRetry;
}

/// Review, choose, send, retry: the steps of every live decision. One guest,
/// group or event owns one pending decision across refreshed reviews and a
/// closed sheet. A controller says what it reviews and how its choice is sent.
mixin LiveDecisions<R extends LiveReview, C extends Object, T extends Object>
    on AnyNotifier<LiveDecisionState<R, C, T>, LiveDecisionState<R, C, T>> {
  LiveDecisionWords get words;

  /// Whether [review] is about what this controller decides.
  bool belongs(R review);

  /// The read that [review] came from.
  AsyncValue<Object?> readOf(R review);

  /// Whether [review] can still be decided on, given what its read shows now.
  bool isNewest(R review, Object? shown) => identical(shown, review);

  Future<T> send(C change);

  /// Throws when [result] does not answer [change].
  void checkResult(R review, C change, T result);

  /// Asks for the next version of [review].
  void readAgain(R review);

  void afterSave(R review, C change) {}
  void afterRefusal(R review, C change) {}

  /// See [LiveWrite.onHeld].
  void holdInIndex(AuthenticatedSession account) {}
  void releaseFromIndex(AuthenticatedSession? account) {}

  late final _write = LiveWrite<C, T>(
    sessionChanged: words.sessionChanged,
    onHeld: holdInIndex,
    onSettled: releaseFromIndex,
  );

  /// The first state of every build.
  @protected
  LiveDecisionState<R, C, T> start() => switch (_write.bind(ref)) {
    null => const LiveDecisionIdle(),
    final error => LiveDecisionUnavailable(error),
  };

  void _requireReview(R review) {
    if (!_write.isCurrent(review.account)) throw words.sessionChanged;
    final read = readOf(review);
    if (read.isLoading ||
        read.hasError ||
        !review.isCurrent ||
        !isNewest(review, read.asData?.value)) {
      throw ValidationException(words.stale);
    }
  }

  /// A new review never replaces a decision without a confirmed answer.
  void open(R review) {
    if (!_write.isCurrent(review.account)) throw words.sessionChanged;
    if (!belongs(review)) throw ValidationException(words.other);
    if (_write.isBusy) return;
    _requireReview(review);
    state = LiveDecisionForm._(review);
  }

  LiveDecisionForm<R, C, T>? get _form => ref.mounted ? state.form : null;

  /// Whether [reload] may leave this review.
  @protected
  bool get mayReload => !_write.isBusy && (_form?.canReload ?? true);

  void reload() {
    final form = _form;
    if (form == null || !mayReload) return;
    readAgain(form.review);
    state = const LiveDecisionIdle();
  }

  /// Keeps what [prepare] makes of the newest review as the choice to send.
  @protected
  void stage(C? Function(R review) prepare) {
    final form = _form;
    if (form == null || !form.canSelect || _write.pending != null) return;
    try {
      _requireReview(form.review);
      state = LiveDecisionForm._(form.review, change: prepare(form.review));
    } catch (error) {
      state = LiveDecisionForm._(form.review, error: error);
    }
  }

  Future<T> submit() =>
      _decide((form) => form.canSubmit, (form) => form.change!);

  /// Chooses and sends in one step.
  @protected
  Future<T> decide(C Function(R review) prepare) =>
      _decide((form) => form.canSelect, (form) => prepare(form.review));

  Future<T> _decide(
    bool Function(LiveDecisionForm<R, C, T> form) ready,
    C Function(LiveDecisionForm<R, C, T> form) prepare,
  ) {
    final form = _form;
    if (form == null || !_write.isCurrent(form.review.account)) {
      return Future.error(words.sessionChanged);
    }
    if (_write.running case final running?) return running;
    if (form.result case final result?) return Future.value(result);
    if (!ready(form) || _write.pending != null) {
      return Future.error(ValidationException(words.nothingChosen));
    }
    try {
      _requireReview(form.review);
      return _send(form.review, prepare(form));
    } catch (error, stackTrace) {
      return Future.error(error, stackTrace);
    }
  }

  Future<T> retry() {
    final form = _form;
    if (form == null || !_write.isCurrent(form.review.account)) {
      return Future.error(words.sessionChanged);
    }
    if (_write.running case final running?) return running;
    final pending = _write.pending;
    if (!form.canRetry || pending == null) {
      return Future.error(ValidationException(words.nothingToRetry));
    }
    return _send(form.review, pending);
  }

  Future<T> _send(R review, C change) {
    void publish(EventAssistancePhase phase, {T? result, Object? error}) =>
        state = LiveDecisionForm._(
          review,
          phase: phase,
          change: change,
          result: result,
          error: error,
        );
    return _write.run(
      review.account,
      change,
      send: () => send(change),
      check: (result) => checkResult(review, change, result),
      started: () => publish(EventAssistancePhase.submitting),
      saved: (result) {
        afterSave(review, change);
        publish(EventAssistancePhase.saved, result: result);
      },
      failed: (error, {required refused}) {
        if (refused) afterRefusal(review, change);
        publish(
          refused
              ? EventAssistancePhase.refreshRequired
              : EventAssistancePhase.retryRequired,
          error: error,
        );
      },
    );
  }
}
