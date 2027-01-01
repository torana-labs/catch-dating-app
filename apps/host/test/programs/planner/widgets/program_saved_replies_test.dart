import 'dart:async';

import 'package:catch_host_app/programs/planner/widgets/program_saved_replies_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_saved_reply_sheet.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/programs/planner_whatsapp_fixtures.dart';
import '../planner_test_pump.dart';

Finder _field(String key) => find.descendant(
  of: find.byKey(ValueKey<String>('host-programme-saved-reply-$key')),
  matching: find.byType(EditableText),
);

final _save = find.byKey(
  const ValueKey<String>('host-programme-saved-reply-save'),
);

typedef _Saved = ({
  String label,
  Map<String, String> texts,
  bool archived,
  int attempt,
});

Future<List<_Saved>> _pumpEditor(
  WidgetTester tester, {
  ProgramCannedReply? reply,
  Future<void> Function(int call)? answer,
}) async {
  final saved = <_Saved>[];
  await pumpPlannerBody(
    tester,
    HostProgramSavedReplySheet(
      isNew: reply == null,
      label: reply?.label ?? '',
      variants: reply?.variants ?? const [],
      onSave:
          ({
            required label,
            required variants,
            required archived,
            required attempt,
          }) {
            saved.add((
              label: label,
              texts: {
                for (final variant in variants)
                  variant.language.name: variant.text,
              },
              archived: archived,
              attempt: attempt,
            ));
            return answer?.call(saved.length) ?? Completer<void>().future;
          },
    ),
  );
  return saved;
}

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('the list opens a saved reply, a new one or a ready-made one', (
    tester,
  ) async {
    final opened = <Object?>[];
    await pumpPlannerBody(
      tester,
      HostProgramSavedRepliesSheet(
        replies: plannerCannedReplies,
        onOpen: (reply) => opened.add(reply.cannedReplyId),
        onNew: (readyMade) => opened.add(readyMade?.$1),
        onRetry: () {},
      ),
    );
    await tester.tap(find.text('Yes, at the staff rate'));
    await tester.tap(
      find.byKey(const ValueKey<String>('host-programme-saved-reply-new')),
    );
    await tester.tap(find.text('What to wear'));
    expect(opened, ['staff-rate', null, 'What to wear']);
  });

  testWidgets('a failed read never says there are none', (tester) async {
    var retried = 0;
    await pumpPlannerBody(
      tester,
      HostProgramSavedRepliesSheet(
        replies: null,
        error: StateError('offline'),
        onOpen: (_) {},
        onNew: (_) {},
        onRetry: () => retried++,
      ),
    );
    expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
    expect(find.text('No saved replies yet.'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('a reply needs a name and a text, and saves each language', (
    tester,
  ) async {
    final saved = await _pumpEditor(tester);
    VoidCallback? onSave() => tester.widget<CatchButton>(_save).onPressed;
    expect(onSave(), isNull);
    await tester.enterText(_field('name'), ' Parking ');
    await tester.pump();
    expect(onSave(), isNull);
    await tester.enterText(_field('text-en'), 'Park at the north gate.');
    await tester.tap(
      find.byKey(const ValueKey<String>('host-programme-saved-reply-add-hi')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('host-programme-saved-reply-add-ta')),
    );
    await tester.pump();
    await tester.enterText(_field('text-hi'), 'उत्तरी गेट पर पार्क करें।');
    await tester.pump();
    await tester.tap(_save);
    await tester.pump();
    // Tamil was opened and left empty, so it is not saved.
    expect(saved.single.label, 'Parking');
    expect(saved.single.texts, {
      'en': 'Park at the north gate.',
      'hi': 'उत्तरी गेट पर पार्क करें।',
    });
    await tester.tap(_save);
    await tester.pump();
    expect(saved, hasLength(1), reason: 'one save at a time');
  });

  testWidgets('a failed save keeps the words and tries the same change', (
    tester,
  ) async {
    final saved = await _pumpEditor(
      tester,
      answer: (_) => Future.error(StateError('offline')),
    );
    await tester.enterText(_field('name'), 'Parking');
    await tester.enterText(_field('text-en'), 'North gate.');
    await tester.pump();
    await tester.tap(_save);
    await tester.pump();
    expect(
      find.text(
        appErrorMessage(StateError('offline'), l10n: AppLocalizationsEn()),
      ),
      findsOneWidget,
    );
    expect(find.text('North gate.'), findsOneWidget);
    await tester.tap(_save);
    await tester.pump();
    await tester.enterText(_field('text-en'), 'South gate.');
    await tester.pump();
    await tester.tap(_save);
    await tester.pump();
    expect(saved.length, 3);
    expect(saved[1].attempt, saved.first.attempt);
    expect(saved[2].attempt, isNot(saved.first.attempt));
  });

  testWidgets('deleting archives what was saved, not what was typed', (
    tester,
  ) async {
    final saved = await _pumpEditor(tester, reply: plannerCannedReplies.first);
    await tester.enterText(_field('name'), 'Something else');
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>('host-programme-saved-reply-delete')),
    );
    await tester.pump();
    expect(saved.single.archived, isTrue);
    expect(saved.single.label, 'Yes, at the staff rate');
  });
}
