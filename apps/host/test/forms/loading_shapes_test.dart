import 'package:catch_host_app/forms/form_automations_body.dart';
import 'package:catch_host_app/forms/form_preview_body.dart';
import 'package:catch_host_app/forms/offer_settings_loading_body.dart';
import 'package:catch_host_app/forms/response_body.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_body.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

/// Every page here loads as its own shapes, drawn from a made-up record. A
/// record the page can't draw would show an error instead of the page.
void main() {
  final pages = <String, Widget>{
    'form preview': const HostFormPreviewBody(definition: null),
    'form automations': HostFormAutomationsBody(
      formId: 'form-1',
      state: null,
      sources: null,
      onEdit: (_) {},
      onPreset: (_) {},
      onLoadMore: () {},
    ),
    'offer payments': const HostOfferSettingsLoadingBody(),
    'answer': HostResponseBody(
      state: const HostResponseState.loading(),
      note: '',
      onNote: (_) {},
      onOpenFile: (_) {},
    ),
    'answers': HostResponsesBody(
      state: const HostResponsesState(status: HostResponsesStatus.loading),
      now: formsNow,
      onSearch: (_) {},
      onOpen: (_) {},
      onLoadMore: () {},
    ),
    'results': HostResponsesResultsBody(
      state: const HostResponsesState(
        status: HostResponsesStatus.content,
        resultsPending: true,
      ),
      onRetry: () {},
    ),
    'sort': HostApplicationSortBody(
      state: const HostApplicationSortState(loading: true),
      tab: HostPileFilter.toSort,
      now: formsNow,
      onTab: (_) {},
      onOpen: (_) {},
      onMove: (_, _) {},
      onLoadMore: () {},
      onRetry: () {},
    ),
  };
  for (final MapEntry(key: name, value: page) in pages.entries) {
    testWidgets('$name loads as its own shapes', (tester) async {
      await pumpFormsBody(tester, page);
      expect(tester.takeException(), isNull);
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byType(CatchLoadingIndicator), findsNothing);
    });
  }
}
