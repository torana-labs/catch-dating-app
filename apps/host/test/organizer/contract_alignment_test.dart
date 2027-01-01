import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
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

    for (final (field, contract) in const [
      (
        PageEditField.name,
        CatchContractConstraints.updateOrganizerCallablePayloadFieldsName,
      ),
      (
        PageEditField.about,
        CatchContractConstraints
            .updateOrganizerCallablePayloadFieldsDescription,
      ),
      (
        PageEditField.area,
        CatchContractConstraints.updateOrganizerCallablePayloadFieldsArea,
      ),
      (
        PageEditField.instagram,
        CatchContractConstraints
            .updateOrganizerCallablePayloadFieldsInstagramHandle,
      ),
      (
        PageEditField.email,
        CatchContractConstraints.updateOrganizerCallablePayloadFieldsEmail,
      ),
    ]) {
      final limits = CatchFormScope.limitsOf(
        tester.element(find.byKey(ValueKey('page-edit-${field.name}'))),
        field,
      );
      expect(limits.maxLength, contract.maxLength, reason: contract.path);
      expect(limits.required, contract.required, reason: contract.path);
    }
    final types = tester.widget<CatchChoiceField<OrganizerType>>(
      find.byKey(const ValueKey('page-edit-type')),
    );
    expect(
      [for (final option in types.options) option.value.name],
      CatchContractConstraints
          .updateOrganizerCallablePayloadFieldsOrganizerType
          .enumValues,
    );
  });

  test('every city a host can pick is one the save takes', () {
    const contract =
        CatchContractConstraints.updateOrganizerCallablePayloadFieldsLocation;
    for (final city in hostCityOptions) {
      expect(city.effectiveMarketId, matches(contract.pattern!));
      expect(
        city.effectiveMarketId.length,
        lessThanOrEqualTo(contract.maxLength!),
      );
    }
  });
}
