part of '../event_success_companion_screen.dart';

@immutable
class FirstHelloActionState {
  const FirstHelloActionState({
    this.startPending = false,
    this.completePending = false,
    this.skipPending = false,
    this.error,
  });

  final bool startPending;
  final bool completePending;
  final bool skipPending;

  /// Why the last of these did not go through.
  final Object? error;
}

class FirstHelloCheckInCard extends StatefulWidget {
  const FirstHelloCheckInCard({
    super.key,
    required this.mission,
    required this.actionState,
    required this.onStart,
    required this.onComplete,
    required this.onSkip,
    this.onPlayCompleteEffect,
  });

  final EventSuccessArrivalMission? mission;
  final FirstHelloActionState actionState;
  final Future<void> Function()? onStart;
  final Future<void> Function(
    EventSuccessArrivalMission mission,
    String answerId,
  )?
  onComplete;
  final VoidCallback? onSkip;
  final Future<void> Function()? onPlayCompleteEffect;

  @override
  State<FirstHelloCheckInCard> createState() => _FirstHelloCheckInCardState();
}

class _FirstHelloCheckInCardState extends State<FirstHelloCheckInCard>
    with SingleTickerProviderStateMixin {
  String? _answerId;
  bool _starting = false;
  bool _saving = false;
  bool _celebrating = false;

  late final AnimationController _celebration;

  @override
  void initState() {
    super.initState();
    _celebration = AnimationController(
      duration: CatchMotion.arrivalCelebration,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _celebration.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mission = widget.mission;
    final starting = widget.actionState.startPending || _starting;
    final saving = widget.actionState.completePending || _saving;
    final skipping = widget.actionState.skipPending;
    if (mission == null) {
      return CompanionStageSurface(
        child: CatchStack(
          children: [
            if (widget.actionState.error case final error?)
              CatchLocalizedErrorBanner(
                error,
                title: l10n.dashboardCheckInFailed,
                context: AppErrorContext.event,
              ),
            CatchButton(
              label: l10n
                  .eventSuccessEventSuccessCompanionArrivalMissionLabelStartFirstHello,
              leading: CatchIcon(CatchIcons.play),
              status: (starting)
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: widget.onStart == null ? null : _start,
              fullWidth: true,
            ),
            CatchButton(
              label: l10n
                  .eventSuccessEventSuccessCompanionArrivalMissionLabelUseNormalCheckIn,
              variant: CatchButtonVariant.quiet,
              leading: CatchIcon(CatchIcons.qrCode),
              status: (skipping)
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: widget.onSkip == null ? null : _skip,
              fullWidth: true,
            ),
          ],
        ),
      );
    }

    final selectedAnswerId = _answerId;
    final card = CompanionStageSurface(
      child: FirstHelloMissionEditor(
        mission: mission,
        selectedAnswerId: selectedAnswerId,
        saving: saving,
        skipping: skipping,
        error: widget.actionState.error,
        onAnswerSelected: _answer,
        onComplete: widget.onComplete == null ? null : _complete,
        onSkip: widget.onSkip == null ? null : _skip,
      ),
    );
    if (!_celebrating) return card;
    // The hello lands: the card swells and settles once while the check-in
    // saves.
    return AnimatedBuilder(
      animation: _celebration,
      builder: (context, child) => Transform.scale(
        scale: 1 + math.sin(_celebration.value * math.pi) * 0.03,
        child: child,
      ),
      child: card,
    );
  }

  /// Starting, checking in and skipping each end the other two.
  bool get _busy =>
      widget.actionState.startPending ||
      widget.actionState.completePending ||
      widget.actionState.skipPending ||
      _starting ||
      _saving;

  void _answer(String answerId) {
    if (!_busy) setState(() => _answerId = answerId);
  }

  void _skip() {
    if (!_busy) widget.onSkip?.call();
  }

  Future<void> _start() async {
    final onStart = widget.onStart;
    if (onStart == null || _busy) return;
    setState(() => _starting = true);
    try {
      await onStart();
    } on Object {
      // The notice over the button says why.
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _complete(String answerId) async {
    final mission = widget.mission;
    final onComplete = widget.onComplete;
    if (mission == null || onComplete == null || _busy) return;
    setState(() {
      _saving = true;
      _celebrating = true;
    });
    // Layer haptic + chime first so the user feels the celebration land
    // before the gradient sweep finishes.
    final playCompleteEffect = widget.onPlayCompleteEffect;
    if (playCompleteEffect != null) unawaited(playCompleteEffect());
    final celebrationFuture = _kStageAnimationsEnabled
        ? _celebration.forward(from: 0)
        : Future<void>.value();
    try {
      // Run the celebration animation in parallel with the network call.
      // Both must complete before we hand off to the next moment, otherwise
      // the gradient sweep snaps off mid-animation when the moment changes.
      await Future.wait([celebrationFuture, onComplete(mission, answerId)]);
    } on Object {
      // The notice over the button says why.
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _celebrating = false;
        });
      }
    }
  }
}

/// The first-hello mission: answer choices plus complete and skip actions.
class FirstHelloMissionEditor extends StatelessWidget {
  const FirstHelloMissionEditor({
    super.key,
    required this.mission,
    required this.selectedAnswerId,
    required this.saving,
    required this.skipping,
    required this.onAnswerSelected,
    required this.onComplete,
    required this.onSkip,
    this.error,
  });

  final EventSuccessArrivalMission mission;
  final String? selectedAnswerId;
  final bool saving;
  final bool skipping;
  final ValueChanged<String> onAnswerSelected;
  final ValueChanged<String>? onComplete;
  final VoidCallback? onSkip;

  /// Why completing or skipping did not go through.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      children: [
        if (mission.answerOptions.isNotEmpty)
          CatchControlField(
            label: l10n.companionFirstHelloAnswer,
            child: CatchAnswerInput<String>(
              options: [
                for (final option in mission.answerOptions)
                  CatchOption(value: option.id, label: option.label),
              ],
              value: selectedAnswerId,
              onChanged: onAnswerSelected,
            ),
          ),
        if (error case final error?)
          CatchLocalizedErrorBanner(
            error,
            title: l10n.dashboardCheckInFailed,
            context: AppErrorContext.event,
          ),
        CatchButton(
          label: l10n
              .eventSuccessEventSuccessCompanionArrivalMissionLabelCompleteCheckIn,
          leading: CatchIcon(CatchIcons.check),
          status: (saving) ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          onPressed: selectedAnswerId == null || onComplete == null
              ? null
              : () => onComplete!(selectedAnswerId!),
          fullWidth: true,
        ),
        CatchButton(
          label: l10n
              .eventSuccessEventSuccessCompanionArrivalMissionLabelCanTFindThem,
          variant: CatchButtonVariant.quiet,
          leading: CatchIcon(CatchIcons.swap),
          status: (skipping)
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          onPressed: onSkip,
          fullWidth: true,
        ),
      ],
    );
  }
}
