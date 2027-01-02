import 'package:catch_host_app/forms/form_preview_screen.dart';
import 'package:catch_host_app/forms/form_questions_screen.dart';
import 'package:catch_host_app/forms/form_screen.dart';
import 'package:catch_host_app/forms/form_settings_screen.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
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
