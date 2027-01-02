import 'dart:math';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_assignment_feature_choice_repository.dart';
import 'package:catch_live/domain/event_assignment_feature_choice.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The current session's private answer review and independent grant controls.
class EventAssignmentFeatureChoicesSection extends ConsumerStatefulWidget {
  const EventAssignmentFeatureChoicesSection({
    super.key,
    required this.eventId,
    required this.session,
  });
  final String eventId;

  /// Null while the sign-in is being read: the answers stay grey until then.
  final AuthenticatedSession? session;
  @override
  ConsumerState<EventAssignmentFeatureChoicesSection> createState() =>
      _EventAssignmentFeatureChoicesSectionState();
}

class _EventAssignmentFeatureChoicesSectionState
    extends ConsumerState<EventAssignmentFeatureChoicesSection>
    with WidgetsBindingObserver {
  EventAssignmentFeatureChoices? _review;
  Object? _error;
  Object? _mutationError;
  bool _loading = true;
  bool _saved = false;
  bool _active = true;
  final _writes = WritesInTurn<void>();

  /// The answers whose change is asked for and not read back yet.
  final _saving = <String>{};

  /// How many changes are not answered yet.
  int _unanswered = 0;
  int _generation = 0;
  int _writeGeneration = 0;

  EventAssignmentFeatureChoiceStore get _repository =>
      ref.read(eventAssignmentFeatureChoiceStoreProvider);

  bool _isCurrent(int generation) =>
      mounted &&
      _active &&
      generation == _generation &&
      identical(
        ref.read(authenticatedSessionProvider).asData?.value,
        widget.session,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _active = true;
      _reload(clearMutationError: true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _generation++;
      _writeGeneration++;
      _active = false;
      setState(() {
        _review = null;
        _error = null;
        _mutationError = null;
        _saving.clear();
        _unanswered = 0;
        _saved = false;
        _loading = true;
      });
    }
  }

  /// Reads the answers. [quiet] keeps them in view meanwhile, as after a
  /// decision, whose button shows the wait. False when another read took over.
  Future<bool> _reload({
    bool clearMutationError = false,
    bool quiet = false,
  }) async {
    if (widget.session == null) return false;
    final generation = ++_generation;
    setState(() {
      if (!quiet) {
        _loading = true;
        _review = null;
      }
      _error = null;
      if (clearMutationError) _mutationError = null;
      _saved = false;
    });
    try {
      final review = await _repository.list(widget.eventId);
      if (!_isCurrent(generation)) return false;
      setState(() {
        _review = review;
        _loading = false;
      });
    } catch (error) {
      if (!_isCurrent(generation)) return false;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
    return true;
  }

  /// Saves one decision; one asked for meanwhile waits for its turn. The
  /// choices are read again once the last is done.
  Future<void> _decide(EventAssignmentFeatureChoice choice) async {
    final writes = _writeGeneration;
    if (_saving.contains(choice.featureId) || !_isCurrent(_generation)) return;
    final grant = !choice.isGranted;
    if (grant && !choice.canGrant) return;
    final random = Random.secure();
    final requestId = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final repository = _repository;
    final eventId = widget.eventId;
    final container = ProviderScope.containerOf(context, listen: false);
    final session = widget.session;
    bool sameAccount() => identical(
      container.read(authenticatedSessionProvider).asData?.value,
      session,
    );
    bool stale() => writes != _writeGeneration || !_isCurrent(_generation);
    setState(() {
      if (_saving.isEmpty) _mutationError = null;
      _saving.add(choice.featureId);
      _unanswered++;
      _saved = false;
    });
    try {
      await _writes.run(
        // Left while it waited: nothing may be allowed any more, but what was
        // taken back still is, as long as it is the same person.
        () async => stale() && (grant || !sameAccount())
            ? null
            : await repository.decide(
                eventId: eventId,
                choice: choice,
                grant: grant,
                requestId: requestId,
              ),
        action: requestId,
      );
    } catch (error) {
      // A timed-out write is uncertain; never show a local optimistic grant.
      if (!stale()) setState(() => _mutationError = error);
    }
    if (stale()) return;
    if (--_unanswered > 0) return;
    // A button waits until its new state is read.
    if (!await _reload(quiet: true) || stale() || _unanswered > 0) return;
    setState(() {
      _saving.clear();
      _saved = _error == null && _mutationError == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (_error case final error?) {
      return CatchLocalizedErrorBanner(
        error,
        title: l.eventMatchingFailed,
        onRetry: () => _reload(clearMutationError: true),
      );
    }
    final choices = _loading
        ? const [_sampleChoice, _sampleChoice]
        : _review?.choices ?? const <EventAssignmentFeatureChoice>[];
    return CatchStack(
      children: [
        CatchText(
          l.eventMatchingDisclosure,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        CatchText(
          l.eventMatchingCoverageNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        if (_mutationError case final error?)
          CatchLocalizedErrorBanner(error, title: l.eventMatchingSaveFailed),
        if (_saved)
          CatchText(
            l.eventMatchingSaved,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.success,
          ),
        if (choices.isEmpty)
          CatchText(
            l.eventMatchingNoChoices,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        // One answer and its decision to a tile. Another can be decided while
        // one saves.
        for (final choice in choices)
          CatchSkeleton.content(
            enabled: _loading,
            child: CatchSurface(
              child: CatchStack(
                children: [
                  CatchText(
                    choice.questionLabel ?? l.eventMatchingUnavailable,
                    variant: CatchTextVariant.titleRow,
                  ),
                  if (choice.answerLabel case final answer?)
                    CatchText(
                      '${l.eventMatchingAnswerLabel}: $answer',
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  CatchButton(
                    label: choice.isGranted
                        ? l.eventMatchingWithdraw
                        : l.eventMatchingAllow,
                    fullWidth: true,
                    variant: choice.isGranted
                        ? CatchButtonVariant.secondary
                        : CatchButtonVariant.primary,
                    status: _saving.contains(choice.featureId)
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: choice.isGranted || choice.canGrant
                        ? () => _decide(choice)
                        : null,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// An answer of the usual length, drawn grey while the real ones load.
const _sampleChoice = EventAssignmentFeatureChoice(
  featureId: '',
  responseId: '',
  questionLabel: CatchSkeleton.sampleDescriptionText,
  answerLabel: CatchSkeleton.sampleMetadataText,
  status: EventAssignmentFeatureChoiceStatus.notGranted,
  revision: 0,
  canGrant: false,
);
