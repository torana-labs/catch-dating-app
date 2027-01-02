import 'dart:async';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;

import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/push_installation_store.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'fcm_service.g.dart';

// Must be top-level — called when app is terminated/backgrounded.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // No UI available here. The OS shows the notification automatically.
  // Data-only processing (if needed) goes here.
}

void registerFirebaseMessagingBackgroundHandler() {
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
}

String? chatRouteFromMessageData(Map<String, Object?> data) {
  final matchId = data['matchId'];
  if (matchId is! String ||
      matchId.trim().isEmpty ||
      matchId.contains('/') ||
      matchId == '.' ||
      matchId == '..') {
    return null;
  }
  final id = Uri.encodeComponent(matchId);
  if (AppConfig.appRole.isHost) return '/host/inbox/$id';
  return '/chats/$id';
}

/// Every push about a Cross Paths invitation opens it, until the two can chat.
String? crossPathsInvitationRouteFromMessageData(Map<String, Object?> data) {
  final invitationId = data['invitationId'];
  if (AppConfig.appRole.isHost ||
      invitationId is! String ||
      invitationId.trim().isEmpty) {
    return null;
  }
  return Routes.crossPathsInvitationScreen.path.replaceFirst(
    ':invitationId',
    Uri.encodeComponent(invitationId),
  );
}

/// Event-room pushes carry an event id, never a match id or network URL.
String? eventChatRouteFromMessageData(Map<String, Object?> data) {
  if (data['type'] != 'eventChatMessage') return null;
  final eventId = data['eventId'];
  if (eventId is! String ||
      eventId.isEmpty ||
      eventId.length > 180 ||
      eventId.trim() != eventId ||
      eventId == '.' ||
      eventId == '..' ||
      eventId.contains('/') ||
      eventId.contains('\\')) {
    return null;
  }
  return Routes.eventChatScreen.path.replaceFirst(
    ':eventId',
    Uri.encodeComponent(eventId),
  );
}

String? hostEventManageRouteFromMessageData(Map<String, Object?> data) {
  if (!AppConfig.appRole.isHost) return null;
  final type = data['type'];
  if (type != 'hostEventManage' &&
      type != 'hostEventReady' &&
      type != 'eventHostManage') {
    return null;
  }
  final organizerId = data['organizerId'];
  final eventId = data['eventId'];
  if (organizerId is! String || organizerId.isEmpty) return null;
  if (eventId is! String || eventId.isEmpty) return null;
  return '/host/organizers/$organizerId/events/$eventId/manage';
}

/// Host notices about the organizer's money: a platform bill that was issued
/// or reminded opens the plan and bill, and Razorpay access that was revoked
/// opens Getting paid to reconnect. The push itself carries no amount.
String? hostOrganizerPaymentsRouteFromMessageData(Map<String, Object?> data) {
  if (!AppConfig.appRole.isHost) return null;
  final screen = switch (data['type']) {
    'organizerBillIssued' => Routes.hostOrganizerBillScreen,
    'organizerRazorpayRevoked' => Routes.hostOrganizerPaymentsScreen,
    _ => null,
  };
  if (screen == null) return null;
  final organizerId = data['organizerId'];
  if (organizerId is! String || organizerId.isEmpty) return null;
  return Uri(
    path: screen.path,
    queryParameters: {'organizerId': organizerId},
  ).toString();
}

/// Host notices about connected agents open Connected agents: one asks for
/// the member's approval, or read unusually many people's details.
String? hostOrganizerAgentsRouteFromMessageData(Map<String, Object?> data) {
  if (!AppConfig.appRole.isHost) return null;
  const agentTypes = {'agentApprovalAsked', 'agentUnusualReading'};
  if (!agentTypes.contains(data['type'])) return null;
  final organizerId = data['organizerId'];
  if (organizerId is! String || organizerId.isEmpty) return null;
  return Uri(
    path: Routes.hostOrganizerScreen.path,
    queryParameters: {'organizerId': organizerId, 'tab': 'agents'},
  ).toString();
}

String? eventCompanionRouteFromMessageData(Map<String, Object?> data) {
  if (AppConfig.appRole.isHost) return null;
  if (data['type'] != 'eventCompanionReady') return null;
  final organizerId = data['organizerId'];
  final eventId = data['eventId'];
  if (organizerId is! String || organizerId.isEmpty) return null;
  if (eventId is! String || eventId.isEmpty) return null;
  return '/organizers/$organizerId/events/$eventId/companion';
}

/// Event pushes open the event page. A feedback request lands there too:
/// the page holds the guest's write-a-review action.
String? eventDetailRouteFromMessageData(Map<String, Object?> data) {
  if (AppConfig.appRole.isHost) return null;
  const eventActivityTypes = {
    'eventReminder',
    'eventSignup',
    'waitlistPromotion',
    'waitlistOffer',
    'waitlistOfferExpiring',
    'waitlistOfferExpired',
    'eventCancelled',
    'eventUpdated',
    'eventFeedback',
  };
  if (!eventActivityTypes.contains(data['type'])) return null;
  final organizerId = data['organizerId'];
  final eventId = data['eventId'];
  if (organizerId is! String || organizerId.isEmpty) return null;
  if (eventId is! String || eventId.isEmpty) return null;
  return '/organizers/$organizerId/events/$eventId';
}

String? organizerRouteFromMessageData(Map<String, Object?> data) {
  if (AppConfig.appRole.isHost || data['type'] != 'organizerUpdate') {
    return null;
  }
  final organizerId = data['organizerId'];
  if (organizerId is! String || organizerId.isEmpty) return null;
  return '/organizers/$organizerId';
}

/// The weekly round-up opens Explore, where the week's plans are.
String? exploreRouteFromMessageData(Map<String, Object?> data) =>
    !AppConfig.appRole.isHost && data['type'] == 'weeklyRoundup'
    ? Routes.exploreScreen.path
    : null;

String? routeFromMessageData(Map<String, Object?> data) {
  if (data['type'] == 'eventChatMessage') {
    return eventChatRouteFromMessageData(data);
  }
  return hostEventManageRouteFromMessageData(data) ??
      hostOrganizerPaymentsRouteFromMessageData(data) ??
      hostOrganizerAgentsRouteFromMessageData(data) ??
      chatRouteFromMessageData(data) ??
      crossPathsInvitationRouteFromMessageData(data) ??
      eventCompanionRouteFromMessageData(data) ??
      eventDetailRouteFromMessageData(data) ??
      organizerRouteFromMessageData(data) ??
      exploreRouteFromMessageData(data);
}

void navigateToMessageRoute(GoRouter router, Map<String, Object?> data) {
  final route = routeFromMessageData(data);
  if (route != null) router.go(route);
}

class FcmService {
  FcmService(
    this._installations,
    this._errorLogger, {
    FirebaseMessaging? messaging,
    Stream<RemoteMessage>? foregroundMessages,
    Stream<RemoteMessage>? openedMessages,
  }) : _messagingOverride = messaging,
       _foregroundMessagesOverride = foregroundMessages,
       _openedMessagesOverride = openedMessages;

  static const _installationIdPreferenceKey = 'catch.pushInstallationId';
  static const _tokenOwnerPreferenceKey = 'catch.pushTokenOwner';
  static const _revokeTokenPreferenceKey = 'catch.pushTokenNeedsRevocation';

  final PushInstallationStore _installations;
  final ErrorLogger _errorLogger;
  final FirebaseMessaging? _messagingOverride;
  final Stream<RemoteMessage>? _foregroundMessagesOverride;
  final Stream<RemoteMessage>? _openedMessagesOverride;
  FirebaseMessaging get _messaging =>
      _messagingOverride ?? FirebaseMessaging.instance;
  Future<void>? _initialization;
  Future<String>? _installationId;
  String? _initializedUid;
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _messageOpenedSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  int _generation = 0;

  bool get isSupportedPlatform =>
      AppConfig.supportsPushMessagingOnCurrentPlatform;

  /// Call once when the authenticated shell mounts.
  Future<void> initialize({
    required String uid,
    required GoRouter router,
    void Function(RemoteMessage message)? onForegroundMessage,
  }) async {
    if (!isSupportedPlatform) return;
    final currentInitialization = _initialization;
    if (_initializedUid == uid && currentInitialization != null) {
      return currentInitialization;
    }

    final generation = ++_generation;
    _initializedUid = uid;
    final initialization = withBackendErrorContext(
      () => _initialize(
        uid: uid,
        router: router,
        generation: generation,
        onForegroundMessage: onForegroundMessage,
      ),
      context: const BackendErrorContext(
        service: BackendService.messaging,
        action: 'initialize push notifications',
        resource: 'push_notifications',
      ),
    );
    _initialization = initialization;

    try {
      await initialization;
    } catch (_) {
      if (identical(_initialization, initialization)) {
        _initialization = null;
        _initializedUid = null;
      }
      rethrow;
    }
  }

  Future<void> reset() async {
    ++_generation;
    _initialization = null;
    _initializedUid = null;
    await _cancelSubscriptions();
  }

  /// Best-effort remote cleanup must never trap sign-out while offline. A
  /// persisted revocation flag prevents reusing this address at the next login.
  Future<void> unregisterCurrentInstallation() async {
    if (!isSupportedPlatform) return;
    final uid = _initializedUid;
    await reset();
    Future<void> attempt(
      Future<void> Function() operation,
      String resource,
    ) async {
      try {
        await operation().timeout(const Duration(seconds: 3));
      } catch (error, stackTrace) {
        _logError(
          error,
          stackTrace,
          resource: resource,
          action: 'unregister push token',
        );
      }
    }

    await attempt(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_revokeTokenPreferenceKey, true);
    }, 'push_installations');
    await Future.wait([
      attempt(() async {
        await _messaging.deleteToken();
        // Leave the flag set: a delayed SDK completion must not clear a newer
        // session's flag. The next initialization completes rotation itself.
      }, 'push_notifications'),
      if (uid != null)
        attempt(() async {
          final id = await _pushInstallationId();
          await _installations.delete(uid: uid, installationId: id);
        }, 'push_installations'),
    ]);
  }

  Future<void> _cancelSubscriptions() async {
    final cancellations = [
      _tokenRefreshSubscription?.cancel(),
      _messageOpenedSubscription?.cancel(),
      _foregroundSubscription?.cancel(),
    ];
    _tokenRefreshSubscription = null;
    _messageOpenedSubscription = null;
    _foregroundSubscription = null;
    await Future.wait(cancellations.whereType<Future<void>>());
  }

  Future<void> _initialize({
    required String uid,
    required GoRouter router,
    required int generation,
    void Function(RemoteMessage message)? onForegroundMessage,
  }) async {
    await _cancelSubscriptions();
    bool isCurrent() => generation == _generation && _initializedUid == uid;
    if (!isCurrent()) return;

    final preferences = await SharedPreferences.getInstance();
    if (!isCurrent()) return;
    final previousOwner = preferences.getString(_tokenOwnerPreferenceKey);
    final needsLegacyRotation =
        previousOwner == null &&
        preferences.containsKey(_installationIdPreferenceKey);
    if (preferences.getBool(_revokeTokenPreferenceKey) == true ||
        needsLegacyRotation ||
        (previousOwner != null && previousOwner != uid)) {
      await _messaging.deleteToken();
      if (!isCurrent()) return;
      await preferences.remove(_revokeTokenPreferenceKey);
    }
    await preferences.setString(_tokenOwnerPreferenceKey, uid);
    if (!isCurrent()) return;

    _foregroundSubscription =
        (_foregroundMessagesOverride ?? FirebaseMessaging.onMessage).listen((
          message,
        ) {
          if (isCurrent() && _isForSession(message, uid)) {
            onForegroundMessage?.call(message);
          }
        });
    _messageOpenedSubscription =
        (_openedMessagesOverride ?? FirebaseMessaging.onMessageOpenedApp)
            .listen((message) {
              if (isCurrent() && _isForSession(message, uid)) {
                _handleTap(router, message);
              }
            });

    // Request permission (no-op on Android < 13, required on iOS).
    await _messaging.requestPermission();
    if (!isCurrent()) return;
    // Catch owns foreground visuals. Do not show a second native iOS banner.
    await _messaging.setForegroundNotificationPresentationOptions();
    if (!isCurrent()) return;

    _tokenRefreshSubscription = _messaging.onTokenRefresh.listen((token) {
      if (isCurrent()) unawaited(_saveToken(uid, token, generation));
    });
    final token = await _currentToken();
    if (!isCurrent()) return;
    if (token != null) await _saveToken(uid, token, generation);
    if (!isCurrent()) return;

    // Terminated tap: app was closed, user tapped notification.
    final initial = await _messaging.getInitialMessage();
    if (isCurrent() && initial != null && _isForSession(initial, uid)) {
      _handleTap(router, initial);
    }
  }

  bool _isForSession(RemoteMessage message, String uid) =>
      (message.data['recipientUid'] == null ||
          message.data['recipientUid'] == uid) &&
      (message.data['appRole'] == null ||
          message.data['appRole'] == AppConfig.appRoleName);

  void _handleTap(GoRouter router, RemoteMessage message) {
    navigateToMessageRoute(router, message.data);
  }

  Future<String?> _currentToken() async {
    if (kIsWeb) {
      return _messaging.getToken(vapidKey: AppConfig.firebaseWebVapidKey);
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final apnsToken = await _waitForApnsToken();
      if (apnsToken == null) return null;
      await _messaging.setAutoInitEnabled(true);
    }

    return _messaging.getToken();
  }

  Future<String?> _waitForApnsToken({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      final token = await _messaging.getAPNSToken();
      if (token != null) return token;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return _messaging.getAPNSToken();
  }

  Future<void> _saveToken(String uid, String token, int generation) async {
    bool isCurrent() => generation == _generation && _initializedUid == uid;
    if (!isCurrent()) return;
    // Installations are the only push address store; senders pick the newest
    // device of the app they target.
    try {
      final installationId = await _pushInstallationId();
      final packageInfo = await PackageInfo.fromPlatform();
      if (!isCurrent()) return;
      await _installations.save(
        uid: uid,
        installationId: installationId,
        fields: {
          'token': token,
          'appRole': AppConfig.appRoleName,
          'environment': AppConfig.environmentName,
          'platform': _platformName,
          'appVersion': packageInfo.version,
          'buildNumber': packageInfo.buildNumber,
          'locale': PlatformDispatcher.instance.locale.toLanguageTag(),
          'timeZone': DateTime.now().timeZoneName,
        },
      );
    } catch (error, stackTrace) {
      _logError(error, stackTrace, resource: 'push_installations');
    }
  }

  void _logError(
    Object error,
    StackTrace stackTrace, {
    required String resource,
    String action = 'save push token',
  }) {
    _errorLogger.logAppException(
      normalizeBackendError(
        error,
        stackTrace: stackTrace,
        context: BackendErrorContext(
          service: resource == 'push_notifications'
              ? BackendService.messaging
              : BackendService.firestore,
          action: action,
          resource: resource,
        ),
      ),
    );
  }

  Future<String> _pushInstallationId() {
    return _installationId ??= _loadOrCreatePushInstallationId();
  }

  Future<String> _loadOrCreatePushInstallationId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_installationIdPreferenceKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final generated =
        '${AppConfig.appRoleName}_${_platformName}_'
        '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}_'
        '${Random.secure().nextInt(1 << 31).toRadixString(36)}';
    await prefs.setString(_installationIdPreferenceKey, generated);
    return generated;
  }

  String get _platformName {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }
}

// keepalive: account-free: FCM service owns app-wide token/message registration
// lifecycle.
@Riverpod(keepAlive: true)
FcmService fcmService(Ref ref) {
  final service = FcmService(
    ref.watch(pushInstallationStoreProvider),
    ref.watch(errorLoggerProvider),
  );
  ref.onDispose(() => unawaited(service.reset()));
  return service;
}
