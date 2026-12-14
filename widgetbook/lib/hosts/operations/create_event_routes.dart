import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/events/data/event_draft_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event_draft.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/hosts/create/create_route_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import '../../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'preview.dart';
import 'role_theme.dart';

@widgetbook.UseCase(
  name: 'Route and wizard states',
  type: CreateRouteScreen,
  path: '[P1 product surfaces]/Host operations',
)
Widget hostCreateEventRouteAndWizardStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'CreateRouteScreen',
    contractId: 'screen.host.event.create',
    children: [
      WidgetbookPageStateCard(
        label: 'route loading',
        child: WidgetbookHostDeviceFrame(
          child: _HostCreateEventScope(
            organizerValue: const AsyncLoading<Organizer?>(),
            child: CreateRouteScreen(organizerId: widgetbookOrganizer.id),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'route error',
        child: WidgetbookHostDeviceFrame(
          child: _HostCreateEventScope(
            organizerValue: AsyncError<Organizer?>(
              StateError('Club fetch failed'),
              StackTrace.empty,
            ),
            child: CreateRouteScreen(organizerId: widgetbookOrganizer.id),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'route offline',
        child: WidgetbookHostDeviceFrame(
          child: _HostCreateEventScope(
            organizerValue: AsyncError<Organizer?>(
              obviousOfflineException(),
              StackTrace.empty,
            ),
            child: CreateRouteScreen(organizerId: widgetbookOrganizer.id),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'missing club',
        child: WidgetbookHostDeviceFrame(
          child: _HostCreateEventScope(
            organizerValue: const AsyncData<Organizer?>(null),
            child: CreateRouteScreen(organizerId: widgetbookOrganizer.id),
          ),
        ),
      ),
    ],
  );
}

class _HostCreateEventScope extends StatelessWidget {
  const _HostCreateEventScope({required this.child, this.organizerValue});

  final Widget child;
  final AsyncValue<Organizer?>? organizerValue;

  @override
  Widget build(BuildContext context) {
    return WidgetbookAppRoleBoundary(
      role: AppRole.host,
      child: WidgetbookFixtureScope(
        overrides: [
          uidProvider.overrideWithValue(AsyncData<String?>(widgetbookHostUid)),
          eventDraftRepositoryProvider.overrideWithValue(
            HostFixtureEventDraftRepository(drafts: const <EventDraft>[]),
          ),
          watchOrganizerProvider(widgetbookOrganizer.id).overrideWith(
            (ref) => switch (organizerValue) {
              AsyncData(:final value) => Stream<Organizer?>.value(value),
              AsyncError(:final error, :final stackTrace) =>
                Stream<Organizer?>.error(error, stackTrace),
              AsyncLoading() => const Stream<Organizer?>.empty(),
              null => Stream<Organizer?>.value(widgetbookOrganizer),
            },
          ),
          // Photo recovery restores before the create flow renders; previews
          // start from an empty in-memory journal instead of device storage.
          commandJournalStorageProvider.overrideWith((ref) {
            final storage = MemoryCommandJournalStorage();
            return () async => storage;
          }),
        ],
        child: WidgetbookThemedHostPreview(
          themeMode: ThemeMode.light,
          child: child,
        ),
      ),
    );
  }
}
