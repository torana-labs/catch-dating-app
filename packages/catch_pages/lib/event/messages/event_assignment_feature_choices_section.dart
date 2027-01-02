import 'dart:math';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_assignment_feature_choice_repository.dart';
import 'package:catch_live/domain/event_assignment_feature_choice.dart';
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
  final AuthenticatedSession session;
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
  String? _savingFeatureId;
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
        _savingFeatureId = null;
        _saved = false;
        _loading = true;
      });
    }
  }

  /// Reads the answers; [quiet] keeps them in view meanwhile, as after a
  /// decision, whose button shows the wait.
  Future<void> _reload({
    bool clearMutationError = false,
    bool quiet = false,
  }) async {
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
      if (!_isCurrent(generation)) return;
      setState(() {
        _review = review;
        _loading = false;
      });
    } catch (error) {
      if (!_isCurrent(generation)) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _decide(EventAssignmentFeatureChoice choice) async {
    final generation = _generation;
    if (_savingFeatureId != null || !_isCurrent(generation)) return;
    final writeGeneration = ++_writeGeneration;
    final grant = !choice.isGranted;
    if (grant && !choice.canGrant) return;
    final random = Random.secure();
    final requestId = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    setState(() {
      _savingFeatureId = choice.featureId;
      _mutationError = null;
    });
    try {
      await _repository.decide(
        eventId: widget.eventId,
        choice: choice,
        grant: grant,
        requestId: requestId,
      );
      if (!_isCurrent(generation)) return;
      await _reload(quiet: true);
      if (writeGeneration == _writeGeneration &&
          _isCurrent(_generation) &&
          _review != null) {
        setState(() => _saved = true);
      }
    } catch (error) {
      if (writeGeneration != _writeGeneration || !_isCurrent(generation)) {
        return;
      }
      // A timed-out write is uncertain; never show a local optimistic grant.
      setState(() => _mutationError = error);
      await _reload(quiet: true);
    } finally {
      if (writeGeneration == _writeGeneration && _isCurrent(_generation)) {
        setState(() => _savingFeatureId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const EventAssignmentFeatureLoadingSection();
    if (_error case final error?) {
      return CatchLocalizedErrorBanner(
        error,
        onRetry: () => _reload(clearMutationError: true),
      );
    }
    return EventAssignmentFeatureChoiceList(
      choices: _review?.choices ?? const [],
      savingFeatureId: _savingFeatureId,
      saved: _saved,
      error: _mutationError,
      onRetry: () => _reload(clearMutationError: true),
      onDecide: _decide,
    );
  }
}

/// The answers while they are being read.
class EventAssignmentFeatureLoadingSection extends StatelessWidget {
  const EventAssignmentFeatureLoadingSection({super.key});

  @override
  Widget build(BuildContext context) => CatchSkeleton.content(
    child: EventAssignmentFeatureChoiceList(
      choices: const [
        EventAssignmentFeatureChoice(
          featureId: '',
          responseId: '',
          questionLabel: CatchSkeleton.sampleDescriptionText,
          answerLabel: CatchSkeleton.sampleMetadataText,
          status: EventAssignmentFeatureChoiceStatus.notGranted,
          revision: 0,
          canGrant: true,
        ),
      ],
      onRetry: () {},
      onDecide: (_) {},
    ),
  );
}

/// What answers are used for, then each answer with its own decision.
class EventAssignmentFeatureChoiceList extends StatelessWidget {
  const EventAssignmentFeatureChoiceList({
    super.key,
    required this.choices,
    required this.onDecide,
    required this.onRetry,
    this.savingFeatureId,
    this.saved = false,
    this.error,
  });

  final List<EventAssignmentFeatureChoice> choices;
  final ValueChanged<EventAssignmentFeatureChoice> onDecide;
  final VoidCallback onRetry;
  final String? savingFeatureId;

  /// The last decision was saved.
  final bool saved;

  /// Why the last decision was not saved.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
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
        if (error case final error?)
          CatchLocalizedErrorBanner(error, onRetry: onRetry),
        if (saved)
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
        // One answer and its decision to a tile. A second tap while one saves
        // is not taken; the buttons keep their look.
        for (final choice in choices)
          CatchSurface(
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
                  variant: choice.isGranted
                      ? CatchButtonVariant.secondary
                      : CatchButtonVariant.primary,
                  status: savingFeatureId == choice.featureId
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: choice.isGranted || choice.canGrant
                      ? () => onDecide(choice)
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
