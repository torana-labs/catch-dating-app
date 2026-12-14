part of 'onboarding_welcome_body.dart';

class WelcomePhrase {
  const WelcomePhrase(this.object, this.activityKind);

  final String object;
  final ActivityKind activityKind;
}

/// The reel's verbs, in order. Each reads after the localized lead verb
/// (`Get`), and the reel always lands on [welcomeLandingPhrase].
const welcomePhraseBank = <WelcomePhrase>[
  WelcomePhrase('running', ActivityKind.socialRun),
  WelcomePhrase('cooking', ActivityKind.dinner),
  WelcomePhrase('quizzing', ActivityKind.pubQuiz),
  WelcomePhrase('on court', ActivityKind.padel),
  WelcomePhrase('climbing', ActivityKind.strengthTraining),
  WelcomePhrase('dancing', ActivityKind.barCrawl),
  WelcomePhrase('stretching', ActivityKind.yoga),
  WelcomePhrase('cycling', ActivityKind.cycling),
  WelcomePhrase('together', ActivityKind.dinner),
  WelcomePhrase('talking', ActivityKind.singlesMixer),
  WelcomePhrase('moving', ActivityKind.socialRun),
];

/// Where the reel lands: `Get out more.`, in ink with the brand's orange stop.
const welcomeLandingPhrase = 'out more';

/// Row 0 is the launch mark; rows 1…n are [welcomePhraseBank]; the last row
/// is [welcomeLandingPhrase].
final welcomeLandingRow = welcomePhraseBank.length + 1;

/// One instant of the reel, derived from elapsed time.
@immutable
class WelcomeReelFrame {
  const WelcomeReelFrame({
    required this.position,
    required this.leadOpacity,
    required this.cursorVisible,
    this.markFade,
  });

  /// The first frame: the launch mark exactly as the native splash drew it.
  static const mark = WelcomeReelFrame(
    position: 0,
    leadOpacity: 0,
    cursorVisible: true,
  );

  /// The landed line, `Get out more.`.
  static final landed = WelcomeReelFrame(
    position: 0.0 + welcomeLandingRow,
    leadOpacity: 1,
    cursorVisible: true,
  );

  /// Reduced motion: no rolling, one cross-fade from the mark ([markFade] 0)
  /// to the landed line ([markFade] 1).
  factory WelcomeReelFrame.crossfade(double value) => WelcomeReelFrame(
    position: 0.0 + welcomeLandingRow,
    leadOpacity: value,
    cursorVisible: true,
    markFade: value,
  );

  /// Which row sits in the line, in rows; fractional while a row slides.
  final double position;

  /// Opacity of the localized lead verb above the line.
  final double leadOpacity;

  /// Whether the launch mark's `_` cursor shows (it blinks once).
  final bool cursorVisible;

  /// Non-null only for the reduced-motion cross-fade.
  final double? markFade;

  bool get isLanded =>
      markFade == null ? position >= welcomeLandingRow : markFade! >= 1;
}

/// The stepped reel: hold on the mark while its cursor blinks, then step
/// through each verb (a slide, then a dwell that shortens mid-reel and
/// lengthens again), then a slower slide onto [welcomeLandingPhrase].
abstract final class WelcomeReelTimeline {
  static final List<int> _stepStartsMs = _buildStepStarts();

  /// Total duration of the reel, mark hold through landing.
  static final Duration duration = CatchMotion.welcomeReelSpan(
    _stepStartsMs.last + CatchMotion.welcomeLandingSlide.inMilliseconds,
  );

  static List<int> _buildStepStarts() {
    final verbSteps = welcomePhraseBank.length;
    final slide = CatchMotion.welcomeStepSlide.inMilliseconds;
    final longest = CatchMotion.welcomeStepDwellLongest.inMilliseconds;
    final shortest = CatchMotion.welcomeStepDwellShortest.inMilliseconds;
    final starts = <int>[];
    var at = CatchMotion.welcomeMarkHold.inMilliseconds;
    for (var step = 0; step < verbSteps; step += 1) {
      starts.add(at);
      final t = verbSteps == 1 ? 0.0 : step / (verbSteps - 1);
      final dwell =
          shortest + ((longest - shortest) * (1 - math.sin(math.pi * t)));
      at += slide + dwell.round();
    }
    // The landing step starts where the last verb's dwell ends.
    starts.add(at);
    return starts;
  }

  static WelcomeReelFrame frameAt(Duration elapsed) =>
      _frameAtMs(elapsed.inMilliseconds);

  static WelcomeReelFrame _frameAtMs(int ms) {
    final cursorVisible =
        ms < CatchMotion.welcomeCursorOff.inMilliseconds ||
        ms >= CatchMotion.welcomeCursorOn.inMilliseconds;
    final holdMs = CatchMotion.welcomeMarkHold.inMilliseconds;
    final leadOpacity =
        ((ms - holdMs) / CatchMotion.welcomeGetFade.inMilliseconds).clamp(
          0.0,
          1.0,
        );

    var position = 0.0;
    for (var step = 0; step < _stepStartsMs.length; step += 1) {
      final start = _stepStartsMs[step];
      if (ms < start) break;
      final isLanding = step == _stepStartsMs.length - 1;
      final slideMs = isLanding
          ? CatchMotion.welcomeLandingSlide.inMilliseconds
          : CatchMotion.welcomeStepSlide.inMilliseconds;
      final raw = ((ms - start) / slideMs).clamp(0.0, 1.0);
      final eased = isLanding
          ? CatchMotion.easeOutCubicCurve.transform(raw)
          : CatchMotion.welcomeStepCurve.transform(raw);
      position = step + eased;
    }

    return WelcomeReelFrame(
      position: position,
      leadOpacity: leadOpacity,
      cursorVisible: cursorVisible,
    );
  }

  static WelcomeReelFrame frameAtProgress(double progress) =>
      _frameAtMs((duration.inMilliseconds * progress).round());
}

double _revealProgress(double value, int order) {
  final totalMs = CatchMotion.welcomeLandingReveal.inMilliseconds;
  final startMs =
      CatchMotion.welcomeRevealStart.inMilliseconds +
      (order * CatchMotion.welcomeRevealStagger.inMilliseconds);
  final endMs = startMs + CatchMotion.welcomeRevealSettle.inMilliseconds;
  final start = startMs / totalMs;
  final end = endMs / totalMs;
  final raw = ((value - start) / (end - start)).clamp(0, 1).toDouble();
  return CatchMotion.welcomeRevealCurve.transform(raw);
}

String _authLocation(BuildContext context) {
  final from = _safeFrom(
    GoRouterState.of(
      context,
    ).uri.queryParameters[context.l10n.onboardingWelcomePageVisiblecopyFrom],
  );
  if (from == null) return context.l10n.onboardingWelcomePageVisiblecopyAuth;

  return Uri(
    path: context.l10n.onboardingWelcomePageVisiblecopyAuth,
    queryParameters: {'from': from},
  ).toString();
}

String? _safeFrom(String? from) {
  if (from == null || from.isEmpty || !from.startsWith('/')) return null;
  final uri = Uri.tryParse(from);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  return uri.toString();
}
