import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_page_review.dart';
import 'package:catch_live/data/event_assistance_cases_repository.dart';
import 'package:catch_live/domain/event_assistance_case.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_cases_page.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_cases_provider.g.dart';

typedef EventAssistanceCasesSession = LivePage<EventAssistanceCasesPage>;

extension EventAssistanceCaseReviews on EventAssistanceCasesSession {
  EventAssistanceCaseReview review(AssistanceOpenHostCase request) {
    if (!isCurrent || !page.cases.any((row) => identical(row, request))) {
      throw ArgumentError('Review a request from this page snapshot.');
    }
    return EventAssistanceCaseReview._(this, request);
  }
}

final class EventAssistanceCaseReview
    extends LiveRowReview<EventAssistanceCasesPage> {
  const EventAssistanceCaseReview._(super.session, this.request);
  final AssistanceOpenHostCase request;

  /// Unchanged means same case, still open, same revision and hash.
  @override
  bool isUnchangedIn(EventAssistanceCasesPage page) => page.cases.any(
    (row) =>
        row is AssistanceOpenHostCase &&
        row.scope == request.scope &&
        row.revision == request.revision &&
        row.sourceHash == request.sourceHash,
  );
}

const caseReviewSessionChanged = BackendOperationException(
  code: 'session-changed',
  message: 'Your sign-in changed. Reload help requests before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review guest help request',
    resource: 'eventAssistanceCases',
  ),
);

@riverpod
class EventAssistanceCases extends _$EventAssistanceCases with LiveAccountRead {
  @override
  AsyncValue<EventAssistanceCasesSession> build(
    EventAssistanceCaseQuery query,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventAssistanceCasesSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceCasesForAccountProvider(query, account: account);
}

/// The help-request page read owner. It is a Firestore listener: it declares
/// no cache tags or lifetime, and commands never invalidate it; the case view
/// triggers deliver their result.
@Riverpod(retry: noAutomaticRetry)
Stream<EventAssistanceCasesSession> eventAssistanceCasesForAccount(
  Ref ref,
  EventAssistanceCaseQuery query, {
  required AuthenticatedSession account,
}) => watchLivePages(
  ref,
  account,
  sessionChanged: caseReviewSessionChanged,
  pages: () => ref
      .watch(eventAssistanceCasesRepositoryProvider)
      .watchPage(query, actorUid: account.uid)
      .map((page) {
        if (page.managerOptions != null &&
            page.managerOptions!.actorUid != account.uid) {
          throw const FormatException(
            'Guest-help choices belong to another manager.',
          );
        }
        return page;
      }),
);
