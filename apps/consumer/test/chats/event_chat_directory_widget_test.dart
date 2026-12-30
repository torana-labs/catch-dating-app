import 'dart:io';
import 'dart:ui' as ui;

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_consumer_app/chats/chat_inbox_screen.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/chats/event_chat_fixtures.dart'
    show roomAccess;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(loadCatchTestFonts);
  setUp(() => AppConfig.configureEntrypointRole(AppRole.consumer));
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('event inbox $dark $scale works without dating data', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              uidProvider.overrideWith((_) => Stream.value('person')),
              eventChatDirectoryProvider.overrideWith(
                (_) => Stream.value([roomAccess(join: true)]),
              ),
              chatsListViewModelProvider.overrideWithValue(
                const AsyncData(
                  ChatsListViewModel(
                    newMatches: [],
                    conversations: [],
                    totalThreadCount: 0,
                  ),
                ),
              ),
              watchMatchesForUserProvider(
                'person',
              ).overrideWith((_) => Stream.value([])),
            ],
            child: RepaintBoundary(
              key: const ValueKey('capture'),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: dark ? AppTheme.dark : AppTheme.light,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const ChatsListScreen(view: ChatsView.groups),
              ),
            ),
          ),
        );
        await pumpFeatureUi(tester);
        expect(find.text('Demo event'), findsOneWidget);
        expect(find.text('Ready to join'), findsOneWidget);
        expect(find.text('Groups'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('capture')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          final file = File(
            '/tmp/catch-event-chat-review/directory-${dark ? 'dark' : 'light'}-$scale.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
        });
      });
    }
  }
  testWidgets('groups that can’t load are never called empty', (tester) async {
    var reads = 0;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          eventChatDirectoryProvider.overrideWith((_) {
            reads++;
            return Stream<List<EventChatAccess>>.error(StateError('offline'));
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EventChatDirectorySection(
              onSelected: (_) {},
              onSeeEvents: () {},
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('We couldn’t load your groups'), findsOneWidget);
    expect(find.text('No event groups yet'), findsNothing);
    final before = reads;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(reads, greaterThan(before));
  });

  testWidgets('an empty directory explains itself', (tester) async {
    var sawEvents = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          eventChatDirectoryProvider.overrideWith(
            (_) => Stream.value(const <EventChatAccess>[]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: EventChatDirectorySection(
              onSelected: (_) {},
              onSeeEvents: () => sawEvents = true,
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.byType(CatchEmptyState), findsOneWidget);
    expect(find.text('No event groups yet'), findsOneWidget);
    await tester.tap(find.text('See events'));
    expect(sawEvents, isTrue);
    expect(tester.takeException(), isNull);
  });
}
