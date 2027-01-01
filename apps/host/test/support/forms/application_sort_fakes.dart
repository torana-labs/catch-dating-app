import 'dart:async';

import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:flutter_test/flutter_test.dart';

/// One form's waiting people, live by review status as the read model is.
class SortFormsFake extends Fake implements HostFormsRepository {
  final _shown = <HostApplicationReviewStatus, List<HostFormInboxEntry>>{};
  final _pagers = <(HostApplicationReviewStatus, _Pager)>[];

  /// The names asked for, in order; null is everyone.
  final queries = <String?>[];

  void show(
    HostApplicationReviewStatus status,
    List<HostFormInboxEntry> entries,
  ) {
    _shown[status] = entries;
    for (final (listed, pager) in _pagers) {
      if (listed == status) pager.show(entries);
    }
  }

  @override
  LivePager<HostFormInboxEntry> watchResponsePages(
    HostFormResponseListRequest request, {
    required int pageSize,
  }) {
    final pager = _Pager();
    queries.add(request.query);
    if (request.reviewStatus case final status?) {
      _pagers.add((status, pager));
      if (_shown[status] case final entries?) pager.show(entries);
    } else {
      pager.show([for (final entries in _shown.values) ...entries]);
    }
    return pager;
  }

  /// A search is read once, and finds people by part of their name.
  @override
  Future<HostFormResponsePage> listResponses(
    HostFormResponseListRequest request,
  ) async {
    queries.add(request.query);
    final name = request.query!.toLowerCase();
    return HostFormResponsePage(
      organizerId: request.organizerId,
      items: const [],
      entries: [
        for (final entry in _shown.values.expand((entries) => entries))
          if (hostFormEntryName(entry)!.toLowerCase().contains(name)) entry,
      ],
      nextCursor: null,
    );
  }

  @override
  Future<HostFormResponseScope?> responseScope(
    HostFormResponseScopeKey key,
  ) async => null;
}

class _Pager implements LivePager<HostFormInboxEntry> {
  // ignore: close_sinks, closed when the provider container disposes.
  final _controller = StreamController<LivePages<HostFormInboxEntry>>();

  void show(List<HostFormInboxEntry> entries) =>
      _controller.add(LivePages(items: entries, hasMore: false));

  @override
  Stream<LivePages<HostFormInboxEntry>> get pages => _controller.stream;

  @override
  void loadMore() {}
}

/// The server's side of sorting, answering when the test says.
class SortApplicationsFake extends Fake implements HostApplicationRepository {
  List<HostApplicationMove> sent = const [];
  late Completer<Map<String, HostApplicationSortOutcome>> _answer;

  /// Every pile sent, a lot at a time, and what the server says of those not
  /// simply sent; a null one fails the lot.
  final answered = <Map<String, HostApplicationPile>>[];
  Map<String, HostApplicationAnswerOutcome>? answerOutcomes = const {};

  @override
  Future<Map<String, HostApplicationAnswerOutcome>> answerApplications({
    required String organizerId,
    required Map<String, HostApplicationPile> piles,
  }) async {
    answered.add(piles);
    final outcomes = answerOutcomes ?? (throw StateError('offline'));
    return {
      for (final id in piles.keys)
        id: outcomes[id] ?? HostApplicationAnswerOutcome.sent,
    };
  }

  /// What counting answers; a null one fails.
  HostApplicationBalanceRead? balance = const HostApplicationBalanceRead();
  int balanceReads = 0;

  @override
  Future<HostApplicationBalanceRead> applicationBalance({
    required String organizerId,
    required String formId,
  }) async {
    balanceReads++;
    return balance ?? (throw StateError('offline'));
  }

  @override
  Future<HostApplicationBalanceRead> chooseApplicationBalance({
    required String organizerId,
    required String formId,
    required HostApplicationBalance? balance,
  }) async {
    final read = this.balance ?? (throw StateError('offline'));
    return this.balance = HostApplicationBalanceRead(
      questions: read.questions,
      balance: balance,
      people: read.people,
      event: read.event,
    );
  }

  @override
  Future<Map<String, HostApplicationSortOutcome>> sortApplications({
    required String organizerId,
    required List<HostApplicationMove> moves,
  }) {
    sent = moves;
    _answer = Completer();
    return _answer.future;
  }

  void answer([Map<String, HostApplicationSortOutcome> outcomes = const {}]) =>
      _answer.complete({
        for (final move in sent)
          move.applicationId:
              outcomes[move.applicationId] ?? HostApplicationSortOutcome.saved,
      });

  void fail() => _answer.completeError(StateError('offline'));
}
