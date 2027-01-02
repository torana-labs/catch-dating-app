import 'dart:async';

import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a title stays away while the outcome is unknown', (
    tester,
  ) async {
    Future<void> pump(Object error) => tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CatchLocalizedErrorBanner(error, title: 'Not saved yet'),
        ),
      ),
    );
    await pump(const PermissionException('Raw diagnostic.'));
    expect(find.text('Not saved yet'), findsOneWidget);
    await pump(writeFailure(TimeoutException('slow')));
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('Not saved yet'), findsNothing);
  });

  testWidgets('mutation recipe tracks state and retains explicit recovery', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final mutation = Mutation<void>();
    var recoveries = 0;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => CatchLocalizedErrorBanner.mutation(
                mutation: ref.watch(mutation),
                onRetry: () => recoveries++,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(CatchNotice), findsNothing);
    final completion = Completer<void>();
    final pending = mutation
        .run(container, (_) => completion.future)
        .catchError((_) {});
    await tester.pump();
    expect(container.read(mutation).isPending, isTrue);
    expect(find.byType(CatchNotice), findsNothing);
    completion.completeError(const PermissionException('Raw diagnostic.'));
    await pending;
    await tester.pump();
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('Raw diagnostic.'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(recoveries, 1);
    await mutation.run(container, (_) async {});
    await tester.pump();
    expect(container.read(mutation).isSuccess, isTrue);
    expect(find.byType(CatchNotice), findsNothing);
    mutation.reset(container);
    await tester.pump();
    expect(container.read(mutation).isIdle, isTrue);
    expect(find.byType(CatchNotice), findsNothing);
  });

  testWidgets(
    'app error mapping follows locale and preserves explicit recovery',
    (tester) async {
      var retries = 0;
      var permissionRecoveries = 0;
      final banners = Column(
        children: [
          CatchLocalizedErrorBanner(
            const NetworkException('timeout', 'Transport diagnostic.'),
            onRetry: () => retries++,
          ),
          CatchLocalizedErrorBanner(
            const PermissionException('Permission diagnostic.'),
            onRetry: () => permissionRecoveries++,
          ),
        ],
      );
      Widget frame(Locale locale) => MaterialApp(
        theme: CatchTheme.light,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('fr')],
        localizationsDelegates: const [
          _ErrorCopyDelegate(),
          ...AppLocalizations.localizationsDelegates,
        ],
        home: Scaffold(body: banners),
      );

      await tester.pumpWidget(frame(const Locale('en')));
      await pumpUntilFound(tester, find.text('Try again'));
      expect(find.text('Try again'), findsNWidgets(2));

      // Reuse the same banner instances: localization must be read at build time.
      await tester.pumpWidget(frame(const Locale('fr')));
      await pumpUntilFound(tester, find.text('Réessayer'));
      expect(find.text('Délai dépassé.'), findsOneWidget);
      expect(find.text('Accès refusé.'), findsOneWidget);
      expect(find.text('Réessayer'), findsNWidgets(2));
      expect(find.text('Try again'), findsNothing);
      expect(find.byType(CatchButton), findsNWidgets(2));
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(CatchNotice, 'Délai dépassé.'),
          matching: find.text('Réessayer'),
        ),
      );
      expect(retries, 1);
      expect(permissionRecoveries, 0);
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(CatchNotice, 'Accès refusé.'),
          matching: find.text('Réessayer'),
        ),
      );
      expect(permissionRecoveries, 1);
    },
  );
}

class _ErrorCopyDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _ErrorCopyDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(
    locale.languageCode == 'fr' ? _FrenchErrorCopy() : AppLocalizationsEn(),
  );

  @override
  bool shouldReload(_ErrorCopyDelegate old) => false;
}

class _FrenchErrorCopy extends AppLocalizationsEn {
  _FrenchErrorCopy() : super('fr');

  @override
  String get coreCatchErrorBannerLabelTryAgain => 'Réessayer';

  @override
  String get coreAppErrorMessageVisiblecopyTheRequestTimedOut =>
      'Délai dépassé.';

  @override
  String get coreAppErrorMessageVisiblecopyYouDoNotHave => 'Accès refusé.';
}
