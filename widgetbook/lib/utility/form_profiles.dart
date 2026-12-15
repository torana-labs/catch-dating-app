import 'package:catch_dating_app/contexts/profiles/domain/form_profile.dart';
import 'package:catch_dating_app/user_profile/presentation/form_profiles_controller.dart';
import 'package:catch_dating_app/user_profile/presentation/form_profiles_screen.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import '../support/widgetbook_harness.dart';
import '../support/page_preview.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Your forms',
  type: FormProfilesScreen,
  path: '[P3 utility surfaces]/Form profiles',
)
Widget formProfilesScreenPreview(BuildContext context) =>
    WidgetbookUtilityDeviceFrame(
      child: WidgetbookFixtureScope(
        overrides: [formProfilesControllerProvider.overrideWith(_Forms.new)],
        child: const FormProfilesScreen(),
      ),
    );

@widgetbook.UseCase(
  name: 'Your forms body states',
  type: FormProfilesBody,
  path: '[P3 utility surfaces]/Form profiles',
)
Widget formProfilesBodyStates(BuildContext context) =>
    WidgetbookPageCatalogFrame(
      title: 'FormProfilesBody',
      contractId: 'route.form_profiles',
      children: [
        for (final entry in <String, CatchAsyncState<FormProfilesState>>{
          'loading': const CatchAsyncState<FormProfilesState>.loading(),
          'content': CatchAsyncState.data(_state()),
          'more to load': CatchAsyncState.data(
            FormProfilesState(
              page: FormProfilePage(
                items: _state().page.items,
                nextCursor: 'next',
              ),
            ),
          ),
          'empty': CatchAsyncState.data(
            FormProfilesState(
              page: FormProfilePage(items: const [], nextCursor: null),
            ),
          ),
          'error': CatchAsyncState<FormProfilesState>.error(
            Exception('Forms could not load'),
          ),
        }.entries)
          WidgetbookPageStateCard(
            label: entry.key,
            child: WidgetbookUtilityDeviceFrame(
              child: CatchRoot(
                child: CatchScreen(
                  topBar: const CatchTopBar(
                    variant: CatchTopBarVariant.tool,
                    title: 'Your forms',
                    back: CatchTopBarBack(label: 'Back'),
                  ),
                  body: FormProfilesBody(
                    forms: entry.value,
                    onOpen: (_) {},
                    onLoadMore: () {},
                    onRetry: () {},
                  ),
                ),
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Row states',
  type: FormProfileRowTile,
  path: '[P3 utility surfaces]/Form profiles',
)
Widget formProfileRowStates(BuildContext context) => WidgetbookPageCatalogFrame(
  title: 'FormProfileRowTile',
  contractId: 'route.form_profiles',
  children: [
    for (final row in [
      ..._state().page.items,
      FormProfileSummary(
        responseId: 'unnamed',
        organizerId: 'hidden',
        formTitle: 'A form from an organiser who has left',
        organizerName: null,
        submittedAt: DateTime(2025, 12, 1),
        claimedAt: null,
        cardFieldCount: 0,
      ),
    ])
      WidgetbookPageStateCard(
        label: row.claimedAt == null ? 'to review' : 'reviewed',
        child: CatchRoot(
          child: CatchSection(
            children: [FormProfileRowTile(row: row, onTap: () {})],
          ),
        ),
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Loading placeholders',
  type: FormProfilesSkeleton,
  path: '[P3 utility surfaces]/Form profiles',
)
Widget formProfilesSkeletonPreview(BuildContext context) =>
    const WidgetbookUtilityDeviceFrame(
      child: CatchRoot(
        child: CatchPageBody.screen(
          variant: CatchPageBodyVariant.fixed,
          children: [FormProfilesSkeleton()],
        ),
      ),
    );

class _Forms extends FormProfilesController {
  @override
  Future<FormProfilesState> build() async => _state();
}

FormProfilesState _state() => FormProfilesState(
  page: FormProfilePage(
    items: [
      FormProfileSummary(
        responseId: 'rsvp-claimed',
        organizerId: 'rsvp',
        formTitle: 'Your community introduction',
        organizerName: 'RSVP Demo',
        submittedAt: DateTime(2026, 9, 20),
        claimedAt: DateTime(2026, 9, 21),
        cardFieldCount: 3,
      ),
      FormProfileSummary(
        responseId: 'rsvp-new',
        organizerId: 'rsvp',
        formTitle: 'Weekend escape',
        organizerName: 'RSVP Demo',
        submittedAt: DateTime(2026, 9, 23),
        claimedAt: null,
        cardFieldCount: 0,
      ),
      FormProfileSummary(
        responseId: 'coffee',
        organizerId: 'coffee',
        formTitle: 'Coffee & conversation',
        organizerName: 'Coffee Club Demo',
        submittedAt: DateTime(2026, 9, 22),
        claimedAt: DateTime(2026, 9, 22),
        cardFieldCount: 1,
      ),
    ],
    nextCursor: null,
  ),
);
