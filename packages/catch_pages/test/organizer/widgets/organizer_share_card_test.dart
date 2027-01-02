import 'package:catch_pages/organizer/organizer_share.dart';
import 'package:catch_pages/organizer/widgets/organizer_share_card.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  testWidgets('renders an editorial club share card', (tester) async {
    final page = buildOrganizerPage(
      buildOrganizer(
        memberCount: 24,
        tags: const ['run club', 'trivia', 'coffee'],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: OrganizerShareCard(page: page)),
      ),
    );

    expect(find.text('ORGANIZER ON OUTMORE'), findsOneWidget);
    expect(find.text('Stride Social'), findsOneWidget);
    expect(find.text('Bandra, Mumbai'), findsOneWidget);
    expect(find.text('24 followers'), findsOneWidget);
    expect(find.text('OUTMORE'), findsOneWidget);
  });

  testWidgets('the share sheet exports a png with the organiser link', (
    tester,
  ) async {
    ShareParams? sharedParams;
    final page = buildOrganizerPage(buildOrganizer(memberCount: 24));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          externalShareLauncherProvider.overrideWithValue((params) async {
            sharedParams = params;
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => CatchIconAction.toolbar(
                icon: CatchIcons.share,
                tooltip: 'Share',
                onPressed: () => showOrganizerShareCardSheet(
                  context,
                  page: page,
                  share: ref.read(externalShareControllerProvider),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(findByTooltip('Share'));
    await pumpFeatureUi(tester);

    expect(find.byKey(CatchShareCardSheet.cardPreviewKey), findsOneWidget);
    expect(find.byType(OrganizerShareCard), findsOneWidget);
    expect(find.text('Stride Social'), findsWidgets);

    await tester.tap(find.byKey(CatchShareCardSheet.shareButtonKey));
    await tester.pump();
    await pumpFeatureUi(tester);
    await tester.runAsync(() async {
      for (var i = 0; i < 20 && sharedParams == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });

    expect(sharedParams?.subject, 'Stride Social');
    expect(sharedParams?.text, contains('/organizers/club-1'));
    expect(sharedParams?.files, hasLength(1));
    expect(sharedParams?.fileNameOverrides, ['outmore-organizer-card.png']);
  });
}
