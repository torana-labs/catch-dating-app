import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_host_app/forms/form_automations_screen.dart';
import 'package:catch_host_app/forms/form_payments_screen.dart';
import 'package:catch_host_app/forms/form_preview_screen.dart';
import 'package:catch_host_app/forms/form_questions_screen.dart';
import 'package:catch_host_app/forms/form_screen.dart';
import 'package:catch_host_app/forms/form_settings_screen.dart';
import 'package:catch_host_app/forms/form_share_screen.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_form_payments_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/responses_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Unread extends HostFormEditorController {
  _Unread(this.error);

  final Object error;

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) async =>
      throw error;
}

// A list read live is only empty when its form is gone.
class _Payments extends HostFormPaymentsController {
  @override
  Stream<HostFormPaymentsState> build(
    String organizerId,
    String formId,
    HostFormPaymentFilter filter,
  ) => Stream.value(const HostFormPaymentsState(items: [], hasMore: false));
}

class _Automations extends HostFormAutomationsController {
  @override
  Future<HostFormAutomationsState> build(
    String organizerId,
    String? formId,
  ) async =>
      const HostFormAutomationsState(rules: [], runs: [], hasMore: false);
}

void main() {
  Future<AppLocalizations> pump(
    WidgetTester tester,
    Widget page,
    Object error,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          hostFormEditorControllerProvider(
            'org_1',
            'form_1',
          ).overrideWith(() => _Unread(error)),
          uidProvider.overrideWith((_) => Stream.value('host-1')),
          hostSavedAudienceFilterOptionsProvider('org_1').overrideWith(
            (_) async => const HostSavedAudienceFilterOptions.empty(),
          ),
          hostFormShareAssetsControllerProvider(
            organizerId: 'org_1',
            formId: 'form_1',
          ).overrideWithValue(AsyncError(error, StackTrace.empty)),
          hostFormPaymentsControllerProvider(
            'org_1',
            'form_1',
            HostFormPaymentFilter.all,
          ).overrideWith(_Payments.new),
          hostFormAutomationsControllerProvider(
            'org_1',
            'form_1',
          ).overrideWith(_Automations.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return tester.element(find.byType(CatchScreen)).l10n;
  }

  for (final (name, page) in const [
    ('the form', HostFormScreen(organizerId: 'org_1', formId: 'form_1')),
    (
      'its settings',
      HostFormSettingsScreen(organizerId: 'org_1', formId: 'form_1'),
    ),
    (
      'its questions',
      HostFormQuestionsScreen(organizerId: 'org_1', formId: 'form_1'),
    ),
    (
      'its preview',
      HostFormPreviewScreen(organizerId: 'org_1', formId: 'form_1'),
    ),
    (
      'its answers',
      HostResponsesScreen(organizerId: 'org_1', formId: 'form_1'),
    ),
    ('its link', HostFormShareScreen(organizerId: 'org_1', formId: 'form_1')),
    (
      'its payments',
      HostFormPaymentsScreen(organizerId: 'org_1', formId: 'form_1'),
    ),
    (
      'its automations',
      HostFormAutomationsScreen(organizerId: 'org_1', formId: 'form_1'),
    ),
  ]) {
    testWidgets('$name says a deleted form is gone, with a way back', (
      tester,
    ) async {
      final l10n = await pump(
        tester,
        page,
        const DocumentNotFoundException('form'),
      );
      expect(find.text(l10n.hostFormGone), findsOneWidget);
      expect(find.byType(CatchErrorBackButton), findsOneWidget);
      expect(find.byType(CatchErrorState), findsNothing);
    });
  }

  testWidgets('a form that did not load can be tried again', (tester) async {
    final l10n = await pump(
      tester,
      const HostFormPreviewScreen(organizerId: 'org_1', formId: 'form_1'),
      StateError('offline'),
    );
    expect(find.text(l10n.hostFormLoadFailed), findsOneWidget);
    expect(find.text(l10n.hostFormGone), findsNothing);
  });
}
