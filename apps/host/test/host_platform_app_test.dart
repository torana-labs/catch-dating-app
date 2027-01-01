import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/parts/event_draft_poster.dart';
import 'package:catch_host_app/host_platform_app.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_pages/frame/app_router_root.dart';
import 'package:catch_test_support/app_shell/kit_copy_check.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => CatchRoot.defaultRegister = CatchRegister.app);

  test('Host root installs only the Host router', () {
    final root = const HostPlatformApp().build(_FakeBuildContext());

    expect(root, isA<AppRouterRoot>());
    expect((root as AppRouterRoot).routerProvider, same(hostGoRouterProvider));
  });

  testWidgets('the app gives the kit its words', (tester) async {
    await expectAppGivesKitWords(
      tester,
      const HostPlatformApp(),
      overrideRouter: hostGoRouterProvider.overrideWithValue,
    );
  });

  testWidgets('Host speaks in the quiet register; a guest preview in the app '
      'register', (tester) async {
    const HostPlatformApp().build(_FakeBuildContext());
    expect(CatchRoot.defaultRegister, CatchRegister.quiet);

    late CatchRegister screen;
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          child: Builder(
            builder: (context) {
              screen = CatchRootScope.registerOf(context);
              return Column(
                children: [
                  const CatchText(
                    'Details',
                    variant: CatchTextVariant.sectionTitle,
                  ),
                  EventDraftPoster(
                    draft: EventDraft(
                      id: 'draft-1',
                      organizerId: 'organizer-1',
                      savedAt: DateTime(2026, 12, 22),
                      name: 'Tuesday Trivia Night',
                    ),
                    untitled: 'Untitled',
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    expect(screen, CatchRegister.quiet);
    final heading = tester.widget<Text>(find.text('Details')).style!;
    // Each phone's own heading size: 14 on Android, 17 on iPhone.
    expect(
      heading.fontSize,
      defaultTargetPlatform == TargetPlatform.iOS ? 17 : 14,
    );
    expect(heading.fontFamily, isNot(contains(CatchFonts.voiceFamily)));
    final poster = tester.widget<Text>(find.text('Tuesday Trivia Night'));
    expect(poster.style!.fontFamily, contains(CatchFonts.voiceFamily));
  }, variant: TargetPlatformVariant.mobile());
}

class _FakeBuildContext extends Fake implements BuildContext {}
