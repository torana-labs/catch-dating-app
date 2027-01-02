import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// The pages one listener has delivered: only the latest is current, and none
/// is once the listener ends.
final class _LiveFeed<P> {
  LivePage<P>? latest;
  bool open = true;
}

/// One delivered page for one sign-in.
final class LivePage<P> {
  LivePage._(this.account, this.page, this._feed);
  final AuthenticatedSession account;
  final P page;
  final _LiveFeed<P> _feed;

  bool get isCurrent => _feed.open && identical(_feed.latest, this);
}

/// One row of a page. The review outlives later pages for as long as the
/// newest one still holds the same version of the row.
abstract class LiveRowReview<P> extends LiveReview {
  const LiveRowReview(this.session);
  final LivePage<P> session;

  /// Whether [page] holds this row unchanged.
  bool isUnchangedIn(P page);

  @override
  AuthenticatedSession get account => session.account;
  @override
  bool get isCurrent {
    final feed = session._feed;
    final latest = feed.latest;
    return feed.open &&
        latest != null &&
        (identical(latest, session) || isUnchangedIn(latest.page));
  }

  @override
  bool get canDecide => isCurrent;
}

/// Listened pages for one sign-in period.
Stream<LivePage<P>> watchLivePages<P>(
  Ref ref,
  AuthenticatedSession account, {
  required AppException sessionChanged,
  required Stream<P> Function() pages,
}) {
  ref.watch(authenticatedSessionProvider);
  requireLiveAccount(ref, account, sessionChanged);
  final feed = _LiveFeed<P>();
  ref.onDispose(() => feed.open = false);
  return pages().map((page) {
    requireLiveAccount(ref, account, sessionChanged);
    return feed.latest = LivePage._(account, page, feed);
  });
}
