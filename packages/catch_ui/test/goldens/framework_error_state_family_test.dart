@Tags(['golden'])
library;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

const _copy = CatchFrameworkErrorCopy(
  title: 'Something went wrong',
  message:
      'This screen hit a temporary app error. Please go back or try again '
      'in a moment.',
  debugDetailsLabel: 'Developer details',
);

/// Mounts [page] as the second route of its own navigator, where a pushed
/// screen that failed to build sits in the app.
Widget _pushedRoute(Widget page) => Navigator(
  onGenerateInitialRoutes: (_, _) => [
    MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
    MaterialPageRoute<void>(builder: (_) => page),
  ],
);

void main() {
  for (final debugDetails in [false, true]) {
    final suffix = debugDetails ? '_debug_details' : '';
    testWidgets('framework fallback shares the error anatomy$suffix', (
      tester,
    ) async {
      await matchCatchGolden(
        tester,
        'framework_error_state$suffix',
        size: const Size(390, 844),
        builder: (_) => _pushedRoute(
          CatchFrameworkErrorState(
            copy: _copy,
            details: FlutterErrorDetails(
              exception: StateError('Sample framework failure'),
            ),
            showDebugDetails: debugDetails,
          ),
        ),
      );
    }, tags: const ['golden']);
  }
}
