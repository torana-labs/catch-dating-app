import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/live/formats_captures.dart';

/// Holds every preview back until [answer] completes.
class _Rotations extends Fake implements EventSuccessRepository {
  final answer = Completer<List<String>>();
  int asked = 0;

  @override
  Future<List<String>> generateGuidedRotations({
    required String eventId,
    required int expectedRevision,
  }) {
    asked++;
    return answer.future;
  }
}

void main() {
  setUpAll(loadCatchTestFonts);

  for (final (name, size) in const [
    ('a phone', Size(390, 2000)),
    ('a wide window', Size(1024, 2000)),
  ]) {
    testWidgets('a second press of Preview asks for nothing on $name', (
      tester,
    ) async {
      final rotations = _Rotations();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...hostFormatsCaptureOverrides(),
            uidProvider.overrideWith((ref) => Stream.value('host-1')),
            eventSuccessRepositoryProvider.overrideWithValue(rotations),
          ],
          child: Consumer(
            builder: (context, ref, child) {
              ref.watch(uidProvider);
              return child!;
            },
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: CatchRoot(
                theme: CatchThemeMode.day,
                child: CatchNoticeOverlay(
                  child: hostFormatsCourtsSetupCapture(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final preview = tester.getCenter(find.text('Preview round 1'));
      await tester.tapAt(preview);
      await tester.pump();
      await tester.tapAt(preview);
      await tester.pump();
      expect(rotations.asked, 1);
      rotations.answer.complete(const []);
      await tester.pump();
    });
  }
}
