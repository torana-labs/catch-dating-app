import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_host_app/forms/form_new_body.dart';
import 'package:catch_host_app/forms/form_new_state.dart';
import 'package:catch_host_app/forms/form_share_body.dart';
import 'package:catch_host_app/forms/forms_body.dart';
import 'package:catch_host_app/forms/forms_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

HostFormTemplateSummary _template(
  String id,
  String title,
  HostFormPurpose purpose,
) => HostFormTemplateSummary(
  templateId: id,
  version: 1,
  title: title,
  description: '$title description',
  purpose: purpose,
  identityPolicy: HostFormIdentityPolicy.phoneVerified,
  sectionCount: 1,
  questionCount: 3,
);

void main() {
  group('Forms', () {
    testWidgets('lists each form with its kind, count, placement and status', (
      tester,
    ) async {
      final opened = <HostFormSummary>[];
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: HostFormsState(
            status: HostFormsStatus.content,
            forms: formsList,
          ),
          onOpenForm: opened.add,
          onCreate: () {},
          onLoadMore: () {},
          onSearch: (_) {},
          onFilters: () {},
        ),
      );

      expect(find.text('Your forms'), findsOneWidget);
      expect(find.text('Join the Sunday run'), findsOneWidget);
      expect(
        find.text('Application · 61 answers · on your page'),
        findsOneWidget,
      );
      expect(find.text('Inquiry · 9 answers · on your page'), findsOneWidget);
      // Only a form that takes no answers says where it stands.
      expect(find.text('Closed · Application · 88 answers'), findsOneWidget);
      expect(find.text('Taking answers'), findsOneWidget);
      expect(find.text('Load more forms'), findsNothing);

      await tester.tap(find.text('Private quiz enquiries'));
      expect(opened.single.formId, 'quiz-enquiries');
    });

    testWidgets('answers waiting show as N new and add up in the stats', (
      tester,
    ) async {
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: HostFormsState(
            status: HostFormsStatus.content,
            forms: formsList,
            newResponseCounts: const {
              'join-the-run': 12,
              'quiz-enquiries': 2,
              'supper-waitlist': 9,
              'summer-league': 0,
            },
          ),
          onOpenForm: (_) {},
          onCreate: () {},
          onLoadMore: () {},
          onSearch: (_) {},
          onFilters: () {},
        ),
      );

      expect(find.text('12 new'), findsOneWidget);
      expect(find.text('2 new'), findsOneWidget);
      expect(find.text('9 new'), findsOneWidget);
      expect(find.text('0 new'), findsNothing);
      final stat = find.byKey(const ValueKey<String>('host-forms-stat-new'));
      expect(
        find.descendant(of: stat, matching: find.text('23')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: stat, matching: find.text('across 3 forms')),
        findsOneWidget,
      );
      final taking = find.byKey(
        const ValueKey<String>('host-forms-stat-taking'),
      );
      expect(
        find.descendant(of: taking, matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: taking, matching: find.text('of 4 forms')),
        findsOneWidget,
      );
      // Every row opens its form, so each keeps its chevron beside the badge.
      final opens = [
        for (final row in find.byType(CatchIndexRow).evaluate())
          find
              .descendant(
                of: find.byWidget(row.widget),
                matching: find.byIcon(CatchIcons.disclosure),
              )
              .evaluate()
              .length,
      ];
      expect(opens, [1, 1, 1, 1]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('the new total waits until every form is counted', (
      tester,
    ) async {
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: HostFormsState(
            status: HostFormsStatus.content,
            forms: formsList,
            newResponseCounts: const {'join-the-run': 12},
          ),
          onOpenForm: (_) {},
          onCreate: () {},
          onLoadMore: () {},
          onSearch: (_) {},
          onFilters: () {},
        ),
      );

      final stat = find.byKey(const ValueKey<String>('host-forms-stat-new'));
      expect(
        find.descendant(of: stat, matching: find.text('—')),
        findsOneWidget,
      );
      expect(find.text('12 new'), findsOneWidget);
    });

    testWidgets('an empty list offers a new form', (tester) async {
      var created = 0;
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: const HostFormsState(status: HostFormsStatus.content),
          onOpenForm: (_) {},
          onCreate: () => created++,
          onLoadMore: () {},
          onSearch: (_) {},
          onFilters: () {},
        ),
      );

      expect(find.text('No forms yet'), findsOneWidget);
      await tester.tap(find.text('New form'));
      expect(created, 1);
    });

    testWidgets('a filter names the list, drops the totals and never says '
        'there are no forms', (tester) async {
      var filters = 0;
      final searched = <String>[];
      Future<void> pump(List<HostFormSummary> forms) => pumpFormsBody(
        tester,
        HostFormsBody(
          state: HostFormsState(
            status: HostFormsStatus.content,
            forms: forms,
            purpose: HostFormPurpose.application,
          ),
          onOpenForm: (_) {},
          onCreate: () {},
          onLoadMore: () {},
          onSearch: searched.add,
          onFilters: () => filters++,
        ),
      );
      await pump([formsList.first]);
      expect(find.text('Applications'), findsOneWidget);
      expect(find.byKey(const ValueKey('host-forms-stat-new')), findsNothing);
      await tester.tap(find.bySemanticsLabel('Filter, 1 on'));
      expect(filters, 1);
      await tester.enterText(find.byType(EditableText), 'run');
      expect(searched, ['run']);

      await pump(const []);
      expect(find.text('No forms match'), findsOneWidget);
      expect(find.text('No forms yet'), findsNothing);
    });

    testWidgets('another page shows Load more, and a failed page Try again', (
      tester,
    ) async {
      var more = 0;
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: HostFormsState(
            status: HostFormsStatus.content,
            forms: formsList,
            canLoadMore: true,
            loadMoreError: StateError('offline'),
          ),
          onOpenForm: (_) {},
          onCreate: () {},
          onLoadMore: () => more++,
          onSearch: (_) {},
          onFilters: () {},
        ),
      );

      expect(find.text('We couldn’t load more.'), findsOneWidget);
      await tester.ensureVisible(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      expect(more, 1);
    });

    testWidgets('loading draws the rows as a skeleton', (tester) async {
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: const HostFormsState.loading(),
          onOpenForm: (_) {},
          onCreate: () {},
          onLoadMore: () {},
          onSearch: (_) {},
          onFilters: () {},
        ),
      );

      expect(find.byType(CatchSkeleton), findsWidgets);
    });
  });

  group('New form', () {
    final templates = [
      _template('blank_form', 'Blank form', HostFormPurpose.intake),
      _template(
        'run_application',
        'Run application',
        HostFormPurpose.application,
      ),
      _template('dinner_intake', 'Dinner enquiry', HostFormPurpose.intake),
      _template('feedback', 'After the night', HostFormPurpose.feedback),
    ];

    test('one kind per purpose, from its first template, the blank last', () {
      final kinds = HostFormNewState.kinds(templates);
      expect(
        [for (final kind in kinds) kind.templateId],
        ['dinner_intake', 'run_application', 'feedback'],
      );
    });

    testWidgets('the kinds say what happens after someone answers', (
      tester,
    ) async {
      final picked = <String>[];
      await pumpFormsBody(
        tester,
        HostFormNewBody(
          state: HostFormNewState(choices: HostFormNewState.kinds(templates)),
          onChoose: picked.add,
          onTemplates: () => picked.add('templates'),
        ),
      );

      expect(find.text('What happens after someone answers?'), findsOneWidget);
      expect(find.text('Application'), findsOneWidget);
      expect(
        find.text('You decide who gets in, then offer them a place'),
        findsOneWidget,
      );
      await tester.tap(find.text('Feedback'));
      await tester.tap(find.text('Start from a template'));
      // One tap each, with nothing to confirm.
      expect(picked, ['feedback', 'templates']);
      expect(find.byType(CatchDock), findsNothing);
    });

    testWidgets('while a form is made nothing else can be tapped', (
      tester,
    ) async {
      var pressed = 0;
      await pumpFormsBody(
        tester,
        HostFormNewBody(
          state: HostFormNewState(
            choices: HostFormNewState.kinds(templates),
            creatingTemplateId: 'feedback',
          ),
          onChoose: (_) => pressed++,
          onTemplates: () => pressed++,
        ),
      );
      await tester.tap(find.text('Application'));
      await tester.tap(find.text('Feedback'));
      await tester.tap(find.text('Start from a template'));
      expect(pressed, 0);
      expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    });

    testWidgets('a form that was not made says so over its card', (
      tester,
    ) async {
      await pumpFormsBody(
        tester,
        HostFormNewBody(
          state: HostFormNewState(
            choices: HostFormNewState.kinds(templates),
            failedTemplateId: 'feedback',
          ),
          onChoose: (_) {},
          onTemplates: () {},
        ),
      );
      final failure = tester.getRect(
        find.text('Your form wasn’t made. Try again.'),
      );
      expect(
        failure.top,
        greaterThan(tester.getRect(find.text('Application')).bottom),
      );
      expect(
        failure.bottom,
        lessThan(tester.getRect(find.text('Feedback')).top),
      );
    });

    testWidgets('the template list names each template', (tester) async {
      await pumpFormsBody(
        tester,
        HostFormNewBody(
          state: HostFormNewState(
            choices: HostFormNewState.templateChoices(templates),
            templates: true,
          ),
          onChoose: (_) {},
          onTemplates: () {},
        ),
      );

      expect(find.text('Start from a template'), findsOneWidget);
      expect(find.text('Dinner enquiry'), findsOneWidget);
      expect(find.text('Blank form'), findsOneWidget);
    });
  });

  group('Share', () {
    testWidgets('copies the link and the code, and sends the link on', (
      tester,
    ) async {
      final shared = <HostFormShareTarget>[];
      await pumpFormsBody(
        tester,
        HostFormShareBody(
          data: const CatchData.ready(
            '${Brand.webOrigin}/lanternlane/join-the-run/',
          ),
          onShare: shared.add,
        ),
      );

      expect(
        find.text('${Brand.webDomain}/lanternlane/join-the-run'),
        findsOneWidget,
      );
      for (final target in HostFormShareTarget.values) {
        await tester.tap(
          find.byKey(ValueKey<String>('host-form-share-${target.name}')),
        );
      }
      expect(shared, HostFormShareTarget.values);
    });

    testWidgets('what did not work is said over what was pressed', (
      tester,
    ) async {
      await pumpFormsBody(
        tester,
        HostFormShareBody(
          data: const CatchData.ready(
            '${Brand.webOrigin}/lanternlane/join-the-run/',
          ),
          failure: const (HostFormShareTarget.apps, 'Nothing opened.'),
          onShare: (_) {},
        ),
      );
      final failure = tester.getRect(find.text('Nothing opened.'));
      expect(
        failure.top,
        greaterThan(tester.getRect(find.text('Send on WhatsApp')).bottom),
      );
      expect(
        failure.bottom,
        lessThan(tester.getRect(find.text('Share with another app')).top),
      );
    });

    testWidgets('while the link loads nothing can be shared', (tester) async {
      final shared = <HostFormShareTarget>[];
      await pumpFormsBody(
        tester,
        HostFormShareBody(data: const CatchData.loading(), onShare: shared.add),
      );
      await tester.tapAt(
        tester.getCenter(find.byKey(const ValueKey('host-form-share-apps'))),
      );
      expect(shared, isEmpty);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });
  });

  testWidgets('a draft says so, and opens', (tester) async {
    var taps = 0;
    await pumpFormsBody(
      tester,
      HostFormsBody(
        state: HostFormsState(
          status: HostFormsStatus.content,
          forms: [formSummary(status: HostFormLifecycleStatus.draft)],
        ),
        onOpenForm: (_) => taps++,
        onCreate: () {},
        onLoadMore: () {},
        onSearch: (_) {},
        onFilters: () {},
      ),
    );

    // Nobody can see a draft, so it names no place it shows.
    expect(
      find.text('Draft · Application · Only you can see it until you publish'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('host-forms-row-join-the-run')));
    expect(taps, 1);
  });
}
