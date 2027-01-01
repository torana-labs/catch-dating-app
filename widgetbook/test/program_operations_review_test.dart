import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_notice.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_operations_outbox.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/programs/program_operations_fixture.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    tags: 'golden',
    'review identifies saved work and dismisses only the selected change',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(460, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final storage = MemoryCommandJournalStorage();
      final journal = createProgramOperationJournal(
        storage: () async => storage,
        currentAccountId: () => 'acct',
      );
      for (final action in ['claim', 'markReady']) {
        await journal.append(
          'acct',
          ProgramOperationOutboxEntry.legObservation(
            programId: 'program-1',
            legId: 'leg-1',
            action: action,
            expectedRevision: 7,
            clientOperationId: action,
            createdAt: DateTime(2026, 2, 14, 14, 30),
          ),
        );
      }
      await journal.flush(
        'acct',
        'program-1',
        (_) async => throw const ValidationException('conflict'),
      );
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWithValue(const AsyncData('acct')),
          isObviouslyOfflineProvider.overrideWithValue(true),
          programOperationsOutboxProvider.overrideWithValue(
            ProgramOperationsOutbox(journal, FakeProgramMutator()),
          ),
          programArrivalsRosterViewProvider(
            'program-1',
            'pickup-1',
          ).overrideWithValue(
            AsyncData((
              value: ProgramArrivalsRoster(
                accessExpiresAt: null,
                programId: 'program-1',
                pickupPointId: 'pickup-1',
                generatedAt: DateTime(2026, 2, 14),
                rows: [arrivalRow()],
                vehicleClasses: const [],
              ),
              snapshotAt: null,
              snapshotExpiresAt: null,
            )),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            // Opens the review sheet the way the staff screens do (Look at
            // them in `StaffOperationsScreen.reviewOperations`).
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: CatchButton(
                    label: 'Review changes',
                    onPressed: () => showCatchBottomSheet<void>(
                      context: context,
                      builder: (_) => const ProgramOperationReviewSheet(
                        programId: 'program-1',
                        accountId: 'acct',
                        pickupPointId: 'pickup-1',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Review changes'));
      await pumpFeatureUi(tester);
      final words = AppLocalizationsEn();
      final claim = find.text(words.programsOperationsClaim);
      final ready = find.text(words.programsOperationsReady);
      expect(find.textContaining('Demo Guest'), findsNWidgets(2));
      expect(claim, findsOneWidget);
      expect(ready, findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('program_screens/program_operations_review.png'),
      );
      // Dismiss the claim, the entry the conflict left first.
      await tester.tap(
        find.descendant(
          of: find.ancestor(of: claim, matching: find.byType(CatchTaskRow)),
          matching: find.text(words.programsOperationsDismiss),
        ),
      );
      await pumpFeatureUi(tester);
      expect(
        (await journal.load('acct')).single.clientOperationId,
        'markReady',
      );
      expect(claim, findsNothing);
      expect(ready, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
