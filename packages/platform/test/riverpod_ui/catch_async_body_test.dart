import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// One read as a whole page body: its shape while it loads, itself, what to
/// say when it is empty, and the app's words with a retry when it failed.
void main() {
  var retries = 0;
  setUp(() => retries = 0);

  Future<void> pump(WidgetTester tester, AsyncValue<List<String>> value) =>
      tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: CatchTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CatchRoot(
              child: CatchScreen(
                body: CatchAsyncBody<List<String>>(
                  value: value,
                  sample: const ['Sample'],
                  onRetry: () => retries += 1,
                  empty: (guests) => guests.isEmpty
                      ? const CatchEmptyState(title: 'No guests yet')
                      : null,
                  sections: (guests) => [
                    CatchSection(
                      children: [for (final guest in guests) CatchText(guest)],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  testWidgets('loads in the shape of its sections, then shows them', (
    tester,
  ) async {
    await pump(tester, const AsyncLoading());
    expect(find.byType(CatchSkeleton), findsOneWidget);
    expect(find.byType(CatchSection), findsOneWidget);
    await pump(tester, const AsyncData(['Asha']));
    expect(find.byType(CatchSkeleton), findsNothing);
    expect(find.text('Asha'), findsOneWidget);
  });

  testWidgets('says so when there is nothing in it', (tester) async {
    await pump(tester, const AsyncData([]));
    expect(find.text('No guests yet'), findsOneWidget);
    expect(find.byType(CatchSection), findsNothing);
  });

  testWidgets('a failed read offers a retry', (tester) async {
    await pump(tester, AsyncError(StateError('down'), StackTrace.empty));
    expect(find.byType(CatchErrorState), findsOneWidget);
    await tester.tap(find.byType(CatchButton));
    expect(retries, 1);
  });
}
