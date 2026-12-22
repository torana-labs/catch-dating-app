import 'dart:async';

import 'package:catch_organizers/data/organizer_page_proof_repository.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'page_proof_controller.g.dart';

/// Proving an imported page, from picking a way to the server's answer.
@immutable
class OrganizerPageProofState {
  const OrganizerPageProofState({
    required this.ways,
    this.attempt,
    this.progress = OrganizerProofProgress.waiting,
    this.pending = false,
    this.failed = false,
  });

  final OrganizerProofOptions ways;

  /// The code on screen; null while the owner picks a way.
  final OrganizerProofAttempt? attempt;
  final OrganizerProofProgress progress;

  /// A code is being made or a calendar read.
  final bool pending;

  /// The last request did not go through.
  final bool failed;

  bool get verified => progress.status == OrganizerProofStatus.verified;

  /// The code on screen can no longer prove the page; a new one can.
  bool get ended => switch (progress.status) {
    OrganizerProofStatus.expired || OrganizerProofStatus.closed => true,
    OrganizerProofStatus.waiting || OrganizerProofStatus.verified => false,
  };

  /// The account an Instagram code goes to.
  String? get catchInstagramHandle =>
      attempt?.catchInstagramHandle ?? ways.catchInstagramHandle;

  OrganizerPageProofState copyWith({
    OrganizerProofAttempt? attempt,
    OrganizerProofProgress? progress,
    bool pending = false,
    bool failed = false,
  }) => OrganizerPageProofState(
    ways: ways,
    attempt: attempt ?? this.attempt,
    progress: progress ?? this.progress,
    pending: pending,
    failed: failed,
  );
}

@riverpod
class OrganizerPageProofController extends _$OrganizerPageProofController {
  StreamSubscription<OrganizerProofProgress>? _answers;
  Timer? _expiry;

  @override
  Future<OrganizerPageProofState> build(String organizerId) async {
    ref.onDispose(_stop);
    final repository = ref.watch(organizerPageProofRepositoryProvider);
    try {
      return OrganizerPageProofState(
        ways: await repository.fetchOptions(organizerId),
      );
    } on Object catch (error) {
      if (!isOrganizerProofDone(error)) rethrow;
      return const OrganizerPageProofState(
        ways: OrganizerProofOptions(options: [], catchInstagramHandle: null),
        progress: OrganizerProofProgress(OrganizerProofStatus.verified),
      );
    }
  }

  /// Makes a code for [method], or a new one once the last has expired. While
  /// a code is fresh this returns the same one, so it also picks a wait back
  /// up after its answer could not be read.
  Future<void> start(OrganizerProofMethod method) async {
    final started = await _run(
      (repository, current) async => OrganizerPageProofState(
        ways: current.ways,
        attempt: await repository.start(
          organizerId: organizerId,
          method: method,
        ),
      ),
    );
    final attempt = started?.attempt;
    if (attempt != null) _follow(attempt);
  }

  /// Reads the Luma calendar for the code.
  Future<OrganizerPageProofState?> check() => _run((repository, current) async {
    final attempt = current.attempt;
    if (attempt == null) return current;
    final answer = await repository.check(attempt.id);
    return current.copyWith(
      // Waiting after a check means the code is not on the calendar.
      progress:
          answer.status == OrganizerProofStatus.waiting &&
              answer.rejection == null
          ? const OrganizerProofProgress(
              OrganizerProofStatus.waiting,
              OrganizerProofRejection.codeNotFound,
            )
          : answer,
    );
  });

  /// Back to the ways to prove the page.
  void chooseAgain() {
    final current = state.asData?.value;
    if (current == null || current.pending) return;
    _stop();
    state = AsyncData(OrganizerPageProofState(ways: current.ways));
  }

  /// Runs one request at a time. Returns what it put on screen, or null when
  /// it was not run or did not go through.
  Future<OrganizerPageProofState?> _run(
    Future<OrganizerPageProofState> Function(
      OrganizerPageProofRepository repository,
      OrganizerPageProofState current,
    )
    action,
  ) async {
    final current = state.asData?.value;
    if (current == null || current.pending || current.verified) return null;
    final repository = ref.read(organizerPageProofRepositoryProvider);
    state = AsyncData(current.copyWith(pending: true));
    try {
      final next = await action(repository, current);
      if (!ref.mounted) return null;
      state = AsyncData(next);
      return next;
    } on Object catch (error) {
      if (!ref.mounted) return null;
      state = AsyncData(
        isOrganizerProofDone(error)
            ? current.copyWith(
                progress: const OrganizerProofProgress(
                  OrganizerProofStatus.verified,
                ),
              )
            : current.copyWith(failed: true),
      );
      return null;
    }
  }

  /// An Instagram proof reaches the server on its own, so its answer comes
  /// from the attempt. A code also runs out on its own: nothing writes that.
  void _follow(OrganizerProofAttempt attempt) {
    _stop();
    if (attempt.method == OrganizerProofMethod.instagramMessage) {
      final logger = ref.read(errorLoggerProvider);
      _answers = ref
          .read(organizerPageProofRepositoryProvider)
          .watch(attempt.id)
          .listen(
            _answered,
            onError: (Object error, StackTrace stackTrace) {
              logger.logError(
                error,
                stackTrace,
                reason: 'Failed to watch a page proof',
              );
              final current = state.asData?.value;
              if (current != null) {
                state = AsyncData(current.copyWith(failed: true));
              }
            },
          );
    }
    final left = attempt.expiresAt.difference(ref.read(appClockProvider).now());
    _expiry = Timer(
      left.isNegative ? Duration.zero : left,
      () =>
          _answered(const OrganizerProofProgress(OrganizerProofStatus.expired)),
    );
  }

  void _answered(OrganizerProofProgress progress) {
    final current = state.asData?.value;
    if (current == null || current.verified || current.attempt == null) return;
    // Only a proof revives a code that has run out.
    if (current.progress.status == OrganizerProofStatus.expired &&
        progress.status == OrganizerProofStatus.waiting) {
      return;
    }
    state = AsyncData(
      current.copyWith(progress: progress, pending: current.pending),
    );
  }

  void _stop() {
    unawaited(_answers?.cancel());
    _answers = null;
    _expiry?.cancel();
    _expiry = null;
  }
}
