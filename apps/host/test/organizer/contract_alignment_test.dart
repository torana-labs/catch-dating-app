import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() => AppConfig.configureEntrypointRole(AppRole.host));
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  testWidgets('organizer page fields stay aligned with update contracts', (
    tester,
  ) async {
    final organizer = buildOrganizer(
      id: 'club-contract',
      ownerUserId: 'host-contract-user',
      instagramHandle: 'catch.club',
      phoneNumber: '+91 98765 43210',
      email: 'hello@catch.club',
    );
    tester.view.physicalSize = const Size(390, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: CatchScreen(
            body: OrganizerPageEditBody(
              state: OrganizerPageEditState(
                organizer: organizer,
                draft: PageEditDraft.of(organizer),
                revision: 1,
                isOwner: true,
              ),
              onField: (_, _) {},
              onType: (_) {},
              onCity: (_) {},
              onFormats: (_) {},
              onListed: (_) {},
              onLogo: () {},
              onAddPhotos: () {},
              onPhoto: (_) {},
              onRetryUpload: (_) {},
              onDropUpload: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final paths = {
      for (final field in tester.widgetList<CatchField<Object?>>(
        find.byWidgetPredicate((widget) => widget is CatchField),
      ))
        if (field.contract case final contract?) contract.path,
    };
    expect(
      paths,
      containsAll(const [
        'updateOrganizerCallablePayload.fields.organizerType',
        'updateOrganizerCallablePayload.fields.name',
        'updateOrganizerCallablePayload.fields.location',
        'updateOrganizerCallablePayload.fields.area',
        'updateOrganizerCallablePayload.fields.description',
        'updateOrganizerCallablePayload.fields.instagramHandle',
        'updateOrganizerCallablePayload.fields.phoneNumber',
        'updateOrganizerCallablePayload.fields.email',
      ]),
    );
  });
}
