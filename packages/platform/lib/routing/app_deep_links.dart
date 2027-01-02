import 'package:catch_kernel/brand.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/routing/route_contract.dart';

const _deepLinkHost = Brand.webDomain;

class AppDeepLinks {
  const AppDeepLinks._();

  /// The organizer's page on the website. [publicPath] is the address the
  /// server gave it; the website sends a link with the record id there too.
  static Uri organizer(String organizerId, {String? publicPath}) {
    if (organizerId.isEmpty) {
      throw ArgumentError.value(organizerId, 'organizerId', 'Missing');
    }
    final path = publicPath != null && _organizerPath.hasMatch(publicPath)
        ? publicPath.split('/').where((segment) => segment.isNotEmpty)
        : ['organizers', organizerId];
    return _websitePage([...path]);
  }

  static Uri eventInvite(String inviteToken) => Uri(
    scheme: 'https',
    host: _deepLinkHost,
    pathSegments: ['invite', inviteToken],
  );

  /// The event's page on the website, whose address names only the event.
  static Uri event({
    required String eventId,
    String? inviteCode,
    String? inviteLinkId,
  }) {
    if (eventId.isEmpty) {
      throw ArgumentError.value(eventId, 'eventId', 'Missing');
    }
    return _websitePage(
      ['events', eventId],
      queryParameters: _eventQuery(
        inviteCode: inviteCode,
        inviteLinkId: inviteLinkId,
      ),
    );
  }

  /// The link that invites people to one pair or team at an event. The
  /// website reads the same address (`eventEntryLink.ts`).
  static Uri eventTeam({required String eventId, required String entryId}) =>
      _websitePage(['events', eventId], queryParameters: {teamParam: entryId});

  static const teamParam = 'team';

  /// Opens the guest's review form with the event's page.
  static const reviewParam = 'review';

  /// Where a judge signs in to give marks. The event's staff list says who
  /// may, so the address holds no secret.
  static Uri eventJudge(String eventId) => _websitePage(['judge', eventId]);

  /// The page for a TV or projector. [token] is the secret that opens it.
  static Uri eventScreen({required String eventId, required String token}) =>
      _websitePage(['screen', eventId, token]);

  static Uri hostOperatorEvent(String eventId) => _httpsRoute(
    Routes.hostOperatorEventScreen.path,
    pathParameters: {'eventId': eventId},
  );

  static String inAppEventPath({
    required String organizerId,
    required String eventId,
    String? inviteCode,
    String? inviteLinkId,
    String? entryId,
    bool opensReview = false,
    AppRole? appRole,
  }) {
    final role = appRole ?? AppConfig.appRole;
    return _inAppRoute(
      role.isHost
          ? Routes.hostAppEventDetailScreen.path
          : Routes.eventDetailScreen.path,
      pathParameters: {'organizerId': organizerId, 'eventId': eventId},
      queryParameters: _eventQuery(
        inviteCode: inviteCode,
        inviteLinkId: inviteLinkId,
        entryId: entryId,
        opensReview: opensReview,
      ),
    ).toString();
  }
}

final _organizerPath = RegExp(r'^/organizers/(?:[a-z0-9-]+/){1,2}$');

/// Website pages end in a slash; without it every visit costs a redirect.
Uri _websitePage(
  List<String> pathSegments, {
  Map<String, String>? queryParameters,
}) => Uri(
  scheme: 'https',
  host: _deepLinkHost,
  pathSegments: [...pathSegments, ''],
  queryParameters: queryParameters,
);

Uri _httpsRoute(
  String routePath, {
  required Map<String, String> pathParameters,
  Map<String, String>? queryParameters,
}) {
  final pathSegments = _pathSegments(routePath, pathParameters);
  return Uri(
    scheme: 'https',
    host: _deepLinkHost,
    pathSegments: pathSegments,
    queryParameters: queryParameters,
  );
}

Uri _inAppRoute(
  String routePath, {
  required Map<String, String> pathParameters,
  Map<String, String>? queryParameters,
}) {
  final route = Uri(
    pathSegments: _pathSegments(routePath, pathParameters),
    queryParameters: queryParameters,
  );
  return Uri.parse('/$route');
}

List<String> _pathSegments(
  String routePath,
  Map<String, String> pathParameters,
) {
  final pathSegments = routePath
      .split('/')
      .where((segment) => segment.isNotEmpty)
      .map((segment) {
        if (!segment.startsWith(':')) return segment;

        final key = segment.substring(1);
        final value = pathParameters[key];
        if (value == null || value.isEmpty) {
          throw ArgumentError.value(value, key, 'Missing route path parameter');
        }
        return value;
      })
      .toList(growable: false);

  return pathSegments;
}

Map<String, String>? _eventQuery({
  String? inviteCode,
  String? inviteLinkId,
  String? entryId,
  bool opensReview = false,
}) {
  final normalizedInviteCode = inviteCode?.trim();
  final normalizedInviteLinkId = inviteLinkId?.trim();
  final query = <String, String>{
    if (normalizedInviteCode != null && normalizedInviteCode.isNotEmpty)
      'invite': normalizedInviteCode,
    if (normalizedInviteLinkId != null && normalizedInviteLinkId.isNotEmpty)
      'il': normalizedInviteLinkId,
    AppDeepLinks.teamParam: ?entryId,
    if (opensReview) AppDeepLinks.reviewParam: '1',
  };
  return query.isEmpty ? null : query;
}
