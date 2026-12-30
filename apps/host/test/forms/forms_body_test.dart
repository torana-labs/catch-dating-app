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
          onClearFilters: () {},
          onRetry: () {},
        ),
      );

      expect(find.text('Your forms'), findsOneWidget);
      expect(find.text('Join the Sunday run'), findsOneWidget);
      expect(find.text('61 responses · on your page'), findsOneWidget);
      expect(find.text('Application'), findsNWidgets(2));
      expect(find.text('Inquiry'), findsOneWidget);
      expect(find.text('Interest list'), findsOneWidget);
      // Three rows plus the Taking answers stat.
      expect(find.text('Taking answers'), findsNWidgets(4));
      expect(find.text('Closed'), findsOneWidget);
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
          onClearFilters: () {},
          onRetry: () {},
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
          onClearFilters: () {},
          onRetry: () {},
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
          onClearFilters: () {},
          onRetry: () {},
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
          onClearFilters: () {},
          onRetry: () {},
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
      expect(find.text('No forms match these filters'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);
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
          onClearFilters: () {},
          onRetry: () {},
        ),
      );

      // The forms already read stay, and one button asks again.
      expect(find.text('Join the Sunday run'), findsOneWidget);
      expect(find.text('Load more forms'), findsNothing);
      expect(find.text('We couldn’t load more forms'), findsOneWidget);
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
          onClearFilters: () {},
          onRetry: () {},
        ),
      );

      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byKey(const ValueKey('host-forms-search')), findsOneWidget);
      expect(find.text('No forms yet'), findsNothing);
    });

    testWidgets('a failed read says so with Try again, never that there are '
        'no forms', (tester) async {
      var retried = 0;
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: HostFormsState(
            status: HostFormsStatus.error,
            error: StateError('offline'),
          ),
          onOpenForm: (_) {},
          onCreate: () {},
          onLoadMore: () {},
          onSearch: (_) {},
          onFilters: () {},
          onClearFilters: () {},
          onRetry: () => retried++,
        ),
      );

      expect(find.text('We couldn’t load your forms'), findsOneWidget);
      expect(find.text('No forms yet'), findsNothing);
      expect(find.text('New form'), findsNothing);
      await tester.tap(find.text('Try again'));
      expect(retried, 1);
    });

    testWidgets('a search with no match names it and clears it', (
      tester,
    ) async {
      final searched = <String>[];
      await pumpFormsBody(
        tester,
        HostFormsBody(
          state: const HostFormsState(
            status: HostFormsStatus.content,
            search: 'chess',
          ),
          onOpenForm: (_) {},
          onCreate: () {},
          onLoadMore: () {},
          onSearch: searched.add,
          onFilters: () {},
          onClearFilters: () {},
          onRetry: () {},
        ),
      );

      expect(find.text('No forms match “chess”'), findsOneWidget);
      expect(find.byKey(const ValueKey('host-forms-search')), findsOneWidget);
      await tester.tap(find.text('Clear search'));
      expect(searched, ['']);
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
          onRetry: () {},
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
      await pumpFormsBody(
        tester,
        HostFormNewBody(
          state: HostFormNewState(
            choices: HostFormNewState.kinds(templates),
            creatingTemplateId: 'feedback',
          ),
          onChoose: (_) {},
          onTemplates: () {},
          onRetry: () {},
        ),
      );
      final rows = tester.widgetList<CatchIndexRow>(find.byType(CatchIndexRow));
      expect(rows.every((row) => row.onTap == null), isTrue);
      expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    });

    testWidgets('templates that could not be read say so with Try again', (
      tester,
    ) async {
      var retried = 0;
      await pumpFormsBody(
        tester,
        HostFormNewBody(
          state: const HostFormNewState(failed: true),
          onChoose: (_) {},
          onTemplates: () {},
          onRetry: () => retried++,
        ),
      );

      expect(find.text('We couldn’t load templates'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(retried, 1);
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
          onRetry: () {},
        ),
      );

      expect(find.text('Start from a template'), findsOneWidget);
      expect(find.text('Dinner enquiry'), findsOneWidget);
      expect(find.text('Blank form'), findsOneWidget);
    });
  });

  group('Share', () {
    testWidgets('shows the link with Copy and the three ways to share', (
      tester,
    ) async {
      var copied = 0;
      final shared = <HostFormShareTarget>[];
      await pumpFormsBody(
        tester,
        HostFormShareBody(
          url: '${Brand.webOrigin}/lanternlane/join-the-run/',
          onCopy: () => copied++,
          onShare: shared.add,
        ),
      );

      expect(
        find.text('${Brand.webDomain}/lanternlane/join-the-run'),
        findsOneWidget,
      );
      await tester.tap(find.text('Copy'));
      await tester.tap(find.text('WhatsApp'));
      await tester.tap(find.text('Embed'));
      expect(copied, 1);
      expect(shared, [HostFormShareTarget.whatsapp, HostFormShareTarget.embed]);
    });

    testWidgets('while the link loads nothing can be shared', (tester) async {
      var copied = 0;
      await pumpFormsBody(
        tester,
        HostFormShareBody(url: null, onCopy: () => copied++, onShare: (_) {}),
      );

      expect(
        tester
            .widget<CatchButton>(
              find.byKey(const ValueKey('host-form-share-story')),
            )
            .onPressed,
        isNull,
      );
      expect(copied, 0);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });
  });

  testWidgets('a form row binds its status tone and opens', (tester) async {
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
        onClearFilters: () {},
        onRetry: () {},
      ),
    );

    expect(find.text('Draft'), findsOneWidget);
    // Nobody can see a draft, so it names no place it shows.
    expect(find.text('Only you can see it until you publish'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-forms-row-join-the-run')));
    expect(taps, 1);
  });
}
