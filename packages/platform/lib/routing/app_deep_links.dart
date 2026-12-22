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

  static Uri hostOperatorEvent(String eventId) => _httpsRoute(
    Routes.hostOperatorEventScreen.path,
    pathParameters: {'eventId': eventId},
  );

  /// The scoped workspace a program staff member lands on from a grant
  /// notification or coordinator share link. An inviteId turns the link into
  /// a single-use claim bound to the recipient's verified phone.
  static Uri hostWorkProgram(String programId, {String? inviteId}) =>
      _httpsRoute(
        Routes.hostWorkProgramScreen.path,
        pathParameters: {'programId': programId},
        queryParameters: inviteId == null
            ? null
            : <String, String>{'invite': inviteId},
      );

  static String inAppEventPath({
    required String organizerId,
    required String eventId,
    String? inviteCode,
    String? inviteLinkId,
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

Map<String, String>? _eventQuery({String? inviteCode, String? inviteLinkId}) {
  final normalizedInviteCode = inviteCode?.trim();
  final normalizedInviteLinkId = inviteLinkId?.trim();
  final query = <String, String>{
    if (normalizedInviteCode != null && normalizedInviteCode.isNotEmpty)
      'invite': normalizedInviteCode,
    if (normalizedInviteLinkId != null && normalizedInviteLinkId.isNotEmpty)
      'il': normalizedInviteLinkId,
  };
  return query.isEmpty ? null : query;
}
