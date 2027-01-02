import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_test_support/ui_captures/support/capture_app_frame.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';

/// Keeps the provider failures of one capture, so a picture that shows one can
/// say which read its fixture left unanswered.
base class CaptureFailureObserver extends ProviderObserver {
  final List<({String provider, Object error, Object cause})> failures = [];

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) =>
      _keep(context, value);

  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) => _keep(context, newValue);

  // A provider that throws while it is built, such as a repository with no
  // Firebase app behind it.
  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) => _add(context, error);

  void _keep(ProviderObserverContext context, Object? value) {
    if (value is AsyncError) _add(context, value.error);
  }

  void _add(ProviderObserverContext context, Object error) {
    final provider = context.provider;
    // A provider that watches a failed one fails with that failure, wrapped.
    var cause = error;
    while (cause is ProviderException) {
      cause = cause.exception;
    }
    failures.add((
      provider: provider.name ?? '${provider.runtimeType}',
      error: error,
      cause: cause,
    ));
  }
}

/// Every widget the apps draw a failure with.
bool isErrorStateWidget(Widget widget) =>
    widget is ErrorWidget ||
    widget is CatchErrorState ||
    widget is CatchFrameworkErrorState ||
    widget is CatchLocalizedErrorBanner ||
    widget is CatchNotice && widget.notice.tone == CatchNoticeTone.danger;

/// The failure a picture shows: the error widgets on screen and the reads
/// behind them.
typedef ShownErrorState = ({List<String> widgets, List<String> reads});

/// What is wrong with a picture: the [error] it shows, and whether a dialog,
/// sheet or page on top of the screen is [cutOff] from it because the capture
/// does not set `includeOverlays`.
typedef CaptureHealth = ({ShownErrorState? error, bool cutOff});

/// The app error state on the screen of [tester], or null when there is none.
///
/// It is one when an error widget is on screen, or when a screen has put a
/// failed read into words (`isExplained`), whichever widget it used, or when
/// the band above the screen says that some of it did not load.
ShownErrorState? shownErrorState(
  WidgetTester tester,
  CaptureFailureObserver observer,
) {
  final widgets = {
    for (final element in find.byWidgetPredicate(isErrorStateWidget).evaluate())
      '${element.widget.runtimeType}',
  };
  // Failures no part of the screen speaks for: the band above it does.
  final frame = find.byType(CaptureAppFrame).evaluate().firstOrNull;
  final unexplained = frame == null
      ? const <Object>[]
      : ProviderScope.containerOf(
          frame,
          listen: false,
        ).read(unexplainedFailuresProvider);
  final said = [
    for (final failure in observer.failures)
      if (isExplained(failure.error) ||
          isExplained(failure.cause) ||
          unexplained.contains(failure.error))
        failure,
  ];
  if (widgets.isEmpty && said.isEmpty) return null;
  final reads = {
    for (final (:provider, error: _, :cause)
        in said.isEmpty ? observer.failures : said)
      '$provider: ${'$cause'.split('\n').first}',
  };
  return (widgets: [...widgets], reads: [...reads]);
}

/// Fails when the screen on [tester] shows one of the app's error states.
///
/// A marketing picture goes on the public website, and a capture whose fixture
/// misses a provider override still renders: the screen catches the failure
/// and draws "Something went wrong". So the picture is refused when it shows
/// an error state ([shownErrorState]).
void expectNoErrorState(
  WidgetTester tester, {
  required String id,
  required CaptureFailureObserver observer,
}) {
  final shown = shownErrorState(tester, observer);
  if (shown == null) return;
  final (:widgets, :reads) = shown;
  fail(
    'The marketing capture $id shows an app error state'
    '${widgets.isEmpty ? '' : ' (${widgets.join(', ')})'}.\n'
    'Answer the failed reads in its providerOverrides:\n'
    '${reads.isEmpty ? '  no provider failed; the fixture state holds the error' : [for (final read in reads) '  $read'].join('\n')}',
  );
}
