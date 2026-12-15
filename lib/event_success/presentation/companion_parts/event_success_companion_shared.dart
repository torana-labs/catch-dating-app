part of '../event_success_companion_screen.dart';

/// Repeating Tickers schedule frames forever, which deadlocks Flutter's
/// `pumpAndSettle` in widget tests. We auto-disable continuous animations
/// when the `FLUTTER_TEST` env var is set (the test runner provides it).
/// Production runs untouched; tests that genuinely want kinetic behaviour
/// can use `pump(Duration(...))` with explicit time advancement.
final bool _kStageAnimationsEnabled = !Platform.environment.containsKey(
  'FLUTTER_TEST',
);

class _PaperExpectationItem {
  const _PaperExpectationItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

List<_PaperExpectationItem> _paperExpectationItems({
  required AppLocalizations l10n,
  required Event event,
  required EventSuccessPlan plan,
  required bool showSelfCheckIn,
  required bool eventEnded,
}) {
  if (eventEnded) {
    return [
      _PaperExpectationItem(
        icon: CatchIcons.like,
        label:
            l10n.eventSuccessEventSuccessCompanionSharedLabelPostEventFollowUp,
      ),
      _PaperExpectationItem(
        icon: CatchIcons.chat,
        label: l10n
            .eventSuccessEventSuccessCompanionSharedLabelConversationStartersStayPrivate,
      ),
    ];
  }
  return [
    _PaperExpectationItem(
      icon: showSelfCheckIn ? CatchIcons.location : CatchIcons.people,
      label: showSelfCheckIn
          ? l10n.eventSuccessEventSuccessCompanionSharedLabelCheckInWhenYou(
              locationName: event.locationName,
            )
          : l10n.eventSuccessEventSuccessCompanionSharedLabelASmallStarterGroup,
    ),
    if (plan.hasModule(EventSuccessModuleCatalog.guidedRotations.id))
      _PaperExpectationItem(
        icon: CatchIcons.swap,
        label: l10n
            .eventSuccessEventSuccessCompanionSharedLabelTimedPartnerRotationsAs,
      )
    else
      _PaperExpectationItem(
        icon: CatchIcons.conversations,
        label: l10n
            .eventSuccessEventSuccessCompanionSharedLabelConversationCuesAppearWhen,
      ),
    if (plan.hasModule(EventSuccessModuleCatalog.liveReveal.id))
      _PaperExpectationItem(
        icon: CatchIcons.instant,
        label: l10n
            .eventSuccessEventSuccessCompanionSharedLabelOneSynchronizedRevealEvery,
      )
    else
      _PaperExpectationItem(
        icon: CatchIcons.locked,
        label: l10n
            .eventSuccessEventSuccessCompanionSharedLabelYourGuideStaysPrivate,
      ),
  ];
}

String _paperTicketTime(Event event) {
  final day = AppTimeFormatters.shortWeekday(event.startTime);
  final time = AppTimeFormatters.time(event.startTime);
  return '$day - $time';
}

String _paperTicketCode(Event event) {
  final compactId = event.id
      .replaceAll(RegExp('[^A-Za-z0-9]'), '')
      .toUpperCase()
      .padRight(7, 'X');
  return 'CTH-${compactId.substring(0, 4)}-${compactId.substring(4, 7)}';
}

/// The spotlight colour for the event's format.
CatchSurfaceColor _companionSpotlightColor(Event event) =>
    switch (catchFormatForActivity(event.activityKind)) {
      CatchFormat.run => CatchSurfaceColor.run,
      CatchFormat.dinner => CatchSurfaceColor.dinner,
      CatchFormat.games => CatchSurfaceColor.games,
      CatchFormat.courts => CatchSurfaceColor.courts,
      CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
    };

/// The moment's motion colours: the accent the stage motif and the reveal
/// cinematic tint their portable assets with, and the ink they read against.
class _CompanionStageTheme {
  const _CompanionStageTheme({
    required this.foreground,
    required this.accent,
    required this.visualAsset,
  });

  final Color foreground;
  final Color accent;
  final EventSuccessMotionAsset visualAsset;

  static _CompanionStageTheme forMoment(
    BuildContext context, {
    required EventSuccessMomentPresentation presentation,
    required EventSuccessPlan plan,
  }) {
    final t = CatchTokens.of(context);
    final activityPalette = ActivityPalette.of(context);
    final choreography = presentation.choreography;
    final visualAsset = eventSuccessMotionAssetForMotif(choreography.motifId);

    if (choreography.paletteTokenId == 'editorial.dark') {
      return _CompanionStageTheme(
        foreground: t.ink,
        accent: t.gold,
        visualAsset: visualAsset,
      );
    }

    final swatch = activityPalette.forKind(
      _activityKindForPaletteTokenId(choreography.paletteTokenId),
    );
    final secondaryTokenId = choreography.accentPaletteTokenId;
    final secondarySwatch = secondaryTokenId == null
        ? null
        : activityPalette.forKind(
            _activityKindForPaletteTokenId(secondaryTokenId),
          );
    final accent = switch (choreography.accentPalettePolicyId) {
      'primary' => swatch.accent,
      'secondary' => secondarySwatch!.accent,
      'secondaryUntilReveal' =>
        plan.revealStatus == EventSuccessRevealStatus.revealed
            ? swatch.accent
            : secondarySwatch!.accent,
      _ => throw StateError(
        'Unsupported Event Success accent palette policy: '
        '${choreography.accentPalettePolicyId}',
      ),
    };
    return _CompanionStageTheme(
      foreground: t.ink,
      accent: accent,
      visualAsset: visualAsset,
    );
  }
}

ActivityKind _activityKindForPaletteTokenId(String id) => switch (id) {
  'activity.running' => ActivityKind.running,
  'activity.walking' => ActivityKind.walking,
  'activity.pickleball' => ActivityKind.pickleball,
  'activity.padel' => ActivityKind.padel,
  'activity.tennis' => ActivityKind.tennis,
  'activity.badminton' => ActivityKind.badminton,
  'activity.cycling' => ActivityKind.cycling,
  'activity.spinClass' => ActivityKind.spinClass,
  'activity.yoga' => ActivityKind.yoga,
  'activity.strengthTraining' => ActivityKind.strengthTraining,
  'activity.pubQuiz' => ActivityKind.pubQuiz,
  'activity.dinner' => ActivityKind.dinner,
  'activity.singlesMixer' => ActivityKind.singlesMixer,
  _ => throw StateError('Unsupported Event Success palette token id: $id'),
};

/// Plays the portable stage asset on the idle-pulse period owned by the
/// generated moment contract.
class _CompanionStageMotifImageState extends State<CompanionStageMotifImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    duration: CatchMotion.eventSuccessPulsePeriod(widget.idlePulsePeriodMs),
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    if (!_kStageAnimationsEnabled) _controller.value = 0.5;
  }

  @override
  void didUpdateWidget(covariant CompanionStageMotifImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.idlePulsePeriodMs != widget.idlePulsePeriodMs) {
      _controller.duration = CatchMotion.eventSuccessPulsePeriod(
        widget.idlePulsePeriodMs,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(widget.foreground, widget.accent, 0.72)!;
    return RepaintBoundary(
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(
          color.withValues(alpha: CatchOpacity.eventSuccessMotifAccent),
          BlendMode.srcIn,
        ),
        child: Lottie.asset(
          widget.visualAsset.path,
          controller: _controller,
          fit: BoxFit.cover,
          repeat: false,
          onLoaded: (_) {
            if (_kStageAnimationsEnabled && !_controller.isAnimating) {
              _controller.repeat();
            }
          },
        ),
      ),
    );
  }
}

String _heroBadgeLabel({
  required bool attended,
  required bool showSelfCheckIn,
  required bool eventEnded,
}) {
  if (attended && eventEnded) return 'Event done';
  if (attended) return 'Checked in';
  if (showSelfCheckIn) return 'Check in open';
  return 'Booked';
}

/// A count that gives a short heartbeat when it climbs: the room filling up.
mixin _CompanionArrivalPulse<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController pulse = AnimationController(
    duration: CatchMotion.pulse,
    vsync: this,
  );

  int _lastCount = 0;

  int get pulseCount;

  @override
  void initState() {
    super.initState();
    _lastCount = pulseCount;
  }

  /// The heartbeat's scale now: a sine from rest to peak and back.
  double get pulseScale => 1.0 + math.sin(pulse.value * math.pi) * 0.08;

  void notePulseCount() {
    if (pulseCount > _lastCount && _kStageAnimationsEnabled) {
      pulse.forward(from: 0);
    }
    _lastCount = pulseCount;
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }
}

class _CompanionArrivalProgressIndicatorState
    extends State<CompanionArrivalProgressIndicator>
    with
        SingleTickerProviderStateMixin,
        _CompanionArrivalPulse<CompanionArrivalProgressIndicator> {
  @override
  int get pulseCount => widget.checkedInCount;

  @override
  void didUpdateWidget(covariant CompanionArrivalProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    notePulseCount();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, child) =>
          Transform.scale(scale: pulseScale, child: child),
      child: CompanionArrivalSection._(checkedInCount: widget.checkedInCount),
    );
  }
}

class _CompanionOthersInRoomTextState extends State<CompanionOthersInRoomText>
    with
        SingleTickerProviderStateMixin,
        _CompanionArrivalPulse<CompanionOthersInRoomText> {
  @override
  int get pulseCount => widget.checkedInCount;

  @override
  void didUpdateWidget(covariant CompanionOthersInRoomText oldWidget) {
    super.didUpdateWidget(oldWidget);
    notePulseCount();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.checkedInCount;
    // A count only: co-presence without exposing anyone's identity.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: AnimatedBuilder(
        animation: pulse,
        builder: (context, child) =>
            Transform.scale(scale: pulseScale, child: child),
        child: CatchBadge(
          label: count == 1
              ? context
                    .l10n
                    .eventSuccessEventSuccessCompanionSharedText1PersonIsChecked
              : context.l10n
                    .eventSuccessEventSuccessCompanionSharedTextCountPeopleInThe(
                      count: count,
                    ),
          tone: CatchBadgeTone.info,
          icon: CatchIcons.people,
        ),
      ),
    );
  }
}
