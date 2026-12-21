import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:material_ui/material_ui.dart';

/// Shared motion tokens for hover/tap feedback, standard transitions, and
/// celebratory success moments.
abstract final class CatchMotion {
  static const Duration none = Duration.zero;

  // System v15 durations and easings (blueprint D22).
  static const Duration instant = GeneratedCatchDurationTokens.instant;
  static const Duration quick = GeneratedCatchDurationTokens.quick;
  static const Duration emphasized = GeneratedCatchDurationTokens.emphasized;
  static const Duration shimmer = GeneratedCatchDurationTokens.shimmer;
  static const Curve enterCurve = GeneratedCatchEasingTokens.enter;
  static const Curve exitCurve = GeneratedCatchEasingTokens.exit;

  // Older names: aliases of the system durations until P7 deletes them.
  static const Duration fast = GeneratedCatchMotionTokens.fast;
  static const Duration micro = GeneratedCatchMotionTokens.micro;
  static const Duration chatScroll = GeneratedCatchMotionTokens.chatScroll;
  static const Duration base = GeneratedCatchMotionTokens.base;
  static const Duration standard = base;
  static const Duration pageStep = GeneratedCatchMotionTokens.pageStep;
  static const Duration calendarScroll =
      GeneratedCatchMotionTokens.calendarScroll;
  static const Duration mediaReorderDebounce = Duration(milliseconds: 400);
  static const Duration searchDebounce = Duration(milliseconds: 300);
  static const Duration eventSuccessActionDebounce = Duration(
    milliseconds: 500,
  );
  static const Duration eventSuccessThresholdTick = Duration(milliseconds: 1);
  static const Duration eventSuccessCeremonyTick = Duration(milliseconds: 100);
  static const Duration slow = GeneratedCatchMotionTokens.slow;
  static const Duration afterglowBeatEntry = Duration(milliseconds: 480);
  static const Duration afterglowCountUp = Duration(milliseconds: 600);
  static const Duration arrivalCelebration = Duration(milliseconds: 800);
  static const Duration snackbar = Duration(seconds: 2);
  static const Duration authOtpCooldownTick = Duration(seconds: 1);
  static const Duration authOtpResendCooldown = Duration(seconds: 60);
  static const Duration revealDrop = Duration(milliseconds: 280);
  static const Duration revealSettle = Duration(milliseconds: 170);
  static const Duration cinematicShort = Duration(seconds: 4);
  static const Duration cinematicMedium = Duration(seconds: 6);
  static const Duration noticeAutoDismiss = Duration(seconds: 6);
  static const Duration formExportPoll = Duration(seconds: 5);
  static const Duration liveLocationPublishThrottle = Duration(seconds: 5);
  static const Duration liveRevealClockTick = Duration(milliseconds: 250);
  static const Duration pulse = Duration(milliseconds: 700);
  static const Duration skeletonShimmer = Duration(milliseconds: 1200);
  static const Duration startupIndicatorDelay = Duration(milliseconds: 600);
  static const Duration authContentEntrance = Duration(milliseconds: 360);

  /// Each block of Host sign-in starts its entrance this long after the one
  /// above it.
  static const Duration authContentStagger = Duration(milliseconds: 70);

  /// The launch stack holds as the launch screen drew it before its strips
  /// start to move.
  static const Duration launchReelPreRoll = Duration(milliseconds: 500);

  /// The second line's rise onto the first once the strips stop.
  static const Duration launchReelJoin = Duration(milliseconds: 440);

  /// The joined wordmark holds this long before the app takes over.
  static const Duration launchReelSettle = Duration(milliseconds: 160);

  /// The launch reel's strips, from first movement to the last word fading.
  static Duration launchReelSpan(int milliseconds) =>
      Duration(milliseconds: milliseconds);

  /// The wordmark's fold into the first screen's header, and the night
  /// ground clearing under it.
  static const Duration launchHandoverFold = Duration(milliseconds: 680);
  static const Duration launchHandoverClear = Duration(milliseconds: 560);

  /// The wordmark fading out instead, where the first screen has no header
  /// for it or motion is reduced.
  static const Duration launchHandoverFade = Duration(milliseconds: 320);

  /// How long the handover waits for a header to land in, and for one that
  /// is still moving into place.
  static const Duration launchHandoverTargetWait = Duration(milliseconds: 600);
  static const Duration launchHandoverSettleWait = Duration(milliseconds: 1600);

  /// Hard caps, so a cold start can never stay on the launch frame. The
  /// handover steps aside after [launchHandoverCap], several times its
  /// slowest run. The boot screen lands [launchReelCapMargin] after the
  /// reel's longest run. Startup work that outlasts [launchStartupCap]
  /// shows its error and retry, and a boot screen that never reports its end
  /// is let through then.
  static const Duration launchHandoverCap = Duration(seconds: 8);
  static const Duration launchReelCapMargin = Duration(seconds: 3);
  static const Duration launchStartupCap = Duration(seconds: 20);

  /// How long Host's Today holds its loading frame on the duties read before
  /// it gives up choosing a landing for an account that runs no organizer
  /// and shows its empty state instead.
  static const Duration hostLandingReadCap = Duration(seconds: 4);

  static Duration eventSuccessCountdown(int seconds) =>
      Duration(seconds: seconds);

  static Duration eventSuccessPulsePeriod(int milliseconds) =>
      Duration(milliseconds: milliseconds);

  /// The second line's rise: a touch past the first line and back.
  static const Curve launchReelJoinCurve = Cubic(0.5, 0, 0.2, 1.15);

  /// The fold into the header.
  static const Curve launchHandoverFoldCurve = Cubic(0.45, 0, 0.15, 1);

  static const Curve standardCurve = GeneratedCatchMotionTokens.standardCurve;
  static const Curve linearCurve = Curves.linear;
  static const Curve easeCurve = Curves.ease;
  static const Curve easeInCubicCurve = Curves.easeInCubic;
  static const Curve easeInOutCurve = Curves.easeInOut;
  static const Curve easeInOutCubicCurve = Curves.easeInOutCubic;
  static const Curve easeOutBackCurve = Curves.easeOutBack;
  static const Curve easeOutCubicCurve = Curves.easeOutCubic;
  static const Curve easeOutCurve = Curves.easeOut;
  static const Curve elasticOutCurve = Curves.elasticOut;
  static const Curve springCurve = GeneratedCatchMotionTokens.springCurve;

  /// The share of the launch handover's fold that clearing the reel takes.
  static double get launchHandoverClearShare =>
      launchHandoverClear.inMicroseconds / launchHandoverFold.inMicroseconds;

  static Duration afterglowBeatDelay(int index) =>
      Duration(milliseconds: index * 1400);
}
