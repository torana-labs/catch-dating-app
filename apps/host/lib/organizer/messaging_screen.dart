import 'dart:async';

import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/messaging_body.dart';
import 'package:catch_host_app/organizer/messaging_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/host_whatsapp_embedded_signup.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's own WhatsApp number. It reads the organizer scope and
/// [hostMessagingSetupProvider], and runs the sender commands on
/// [hostAudienceControllerProvider]. On the web, Connect runs Meta's sign-up
/// here; the phone apps open this same screen in the browser instead. The
/// number is read again whenever the app comes back to the front, and for a
/// minute after a test, because Meta reports what happened to the server.
class OrganizerMessagingScreen extends ConsumerStatefulWidget {
  const OrganizerMessagingScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<OrganizerMessagingScreen> createState() =>
      _OrganizerMessagingScreenState();
}

class _OrganizerMessagingScreenState
    extends ConsumerState<OrganizerMessagingScreen> {
  /// Where a host adds a card, and writes a message, for their number.
  static final _managerHome = Uri.https(
    'business.facebook.com',
    '/wa/manage/home/',
  );
  static final _managerMessages = Uri.https(
    'business.facebook.com',
    '/wa/manage/message-templates/',
  );

  late final AppLifecycleListener _lifecycle;
  OrganizerMessagingAction? _running;
  bool _sendingTest = false;
  final _commands = WritesInTurn<void>();

  /// Why the last command, or the last test, did not go through.
  String? _failure;
  String? _testError;
  Timer? _nextCheck;
  int _checksLeft = hostWhatsappTestChecks;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _nextCheck?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.has(OrganizerPermission.messages)) {
      body = OrganizerLockedBody(
        member: member,
        permission: OrganizerPermission.messages,
      );
    } else {
      // Once the number is connected, or cut off, an old failure is past.
      ref.listen(hostMessagingSetupProvider(organizer.id), (before, now) {
        final old = before?.value;
        final next = now.value;
        if (old == null || next == null) return;
        if (old.connection?.status != next.connection?.status) {
          setState(() => _failure = _testError = null);
        }
      });
      final setup = catchAsyncStateFromAsyncValue(
        ref.watch(hostMessagingSetupProvider(organizer.id)),
      );
      final state = OrganizerMessagingState(
        setup: setup.value,
        error: setup.error,
        embeddedSignupSupported: hostWhatsappEmbeddedSignupSupported,
        connectsInBrowser:
            !hostWhatsappEmbeddedSignupSupported &&
            AppConfig.hostWebAppUrl != null,
        running: _running,
        sendingTest: _sendingTest,
        failure: _failure,
        testError: _testError,
        dialCode: marketForCityName(organizer.location).dialCode,
      );
      if (state.stage == OrganizerMessagingStage.checking) _checkSoon();
      body = OrganizerMessagingBody(
        state: state,
        onAction: (action) => unawaited(_act(organizer.id, state, action)),
        onSendTest: (phone) => unawaited(_sendTest(organizer.id, state, phone)),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-messaging-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostWhatsappTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }

  void _refresh() {
    if (mounted) ref.invalidate(hostMessagingSetupProvider(widget.organizerId));
  }

  /// The host asked, so what went wrong before is answered.
  void _readAgain() {
    setState(() => _failure = null);
    _refresh();
  }

  void _checkSoon() {
    if (_checksLeft == 0 || (_nextCheck?.isActive ?? false)) return;
    _nextCheck = Timer(hostWhatsappTestCheckEvery, () {
      _checksLeft--;
      _refresh();
    });
  }

  Future<void> _act(
    String organizerId,
    OrganizerMessagingState state,
    OrganizerMessagingAction action,
  ) async {
    final setup = state.setup;
    final connection = state.connection;
    final l10n = context.l10n;
    // Read before anything waits: a sign-up that finishes after the screen
    // closed still completes the connection.
    final commands = ref.read(hostAudienceControllerProvider);
    final links = ref.read(externalLinkControllerProvider);
    Future<void> open(Uri url) async {
      if (!await links.openExternal(url)) {
        throw const ExternalActionException('The page could not open.');
      }
    }

    switch (action) {
      case OrganizerMessagingAction.refresh:
        _readAgain();
      case OrganizerMessagingAction.connect:
        if (setup == null) return;
        final webApp = AppConfig.hostWebAppUrl;
        await _run(action, () async {
          if (state.embeddedSignupSupported) {
            final result = await startHostWhatsappEmbeddedSignup(
              setup.embeddedSignup,
            );
            await commands.completeWhatsappConnection(
              organizerId: organizerId,
              result: result,
            );
          } else if (webApp != null) {
            await open(organizerMessagingBrowserUrl(webApp, organizerId));
          }
        });
      case OrganizerMessagingAction.openManager:
        await _run(
          action,
          () => open(
            state.stage == OrganizerMessagingStage.messageNeeded
                ? _managerMessages
                : _managerHome,
          ),
        );
      case OrganizerMessagingAction.disconnect:
        if (connection == null) return;
        final confirmed = await showCatchAdaptiveDialog<bool>(
          context: context,
          title: l10n.hostWhatsappDisconnectTitle,
          message: l10n.hostWhatsappDisconnectBody,
          actions: [
            CatchDialogAction(label: l10n.hostOrganizerCancel, value: false),
            CatchDialogAction(
              label: l10n.hostOrganizerPaymentAccountDisconnect,
              value: true,
              isDestructive: true,
            ),
          ],
        );
        if (confirmed != true) return;
        await _run(
          action,
          () => commands.disconnectWhatsapp(
            organizerId: organizerId,
            connectionId: connection.connectionId,
          ),
        );
    }
  }

  Future<void> _sendTest(
    String organizerId,
    OrganizerMessagingState state,
    String phone,
  ) async {
    final connection = state.connection;
    final template = state.testTemplate;
    if (connection == null || template == null) return;
    final commands = ref.read(hostAudienceControllerProvider);
    await _run(null, () async {
      await commands.sendWhatsappTest(
        organizerId: organizerId,
        connectionId: connection.connectionId,
        templateId: template.templateId,
        toE164: phone,
        templateVariables: organizerMessagingTestVariables(template),
      );
      _checksLeft = hostWhatsappTestChecks;
      if (mounted) showCatchNotice(context, context.l10n.hostWhatsappTestSent);
    }, phone: phone);
  }

  /// Runs one command after another; without an [action] it is the test, to
  /// [phone].
  Future<void> _run(
    OrganizerMessagingAction? action,
    Future<void> Function() command, {
    String? phone,
  }) => _commands.run(() => _runNow(action, command), action: (action, phone));

  Future<void> _runNow(
    OrganizerMessagingAction? action,
    Future<void> Function() command,
  ) async {
    if (!mounted) return;
    setState(() {
      _running = action;
      _sendingTest = action == null;
      _failure = null;
      _testError = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_OrganizerMessagingScreenState._runNow:await:command watch CAT156 -- Carried from the WhatsApp setup section: each action is a hostAudienceControllerProvider sender command that refreshes the setup read itself; _runNow only holds the local running flag and why it failed.
      await command();
    } on Object catch (error) {
      if (mounted) {
        final words = appErrorMessage(
          error,
          l10n: context.l10n,
          context: AppErrorContext.organizer,
        );
        setState(() => action == null ? _testError = words : _failure = words);
      }
    } finally {
      if (mounted) {
        setState(() {
          _running = null;
          _sendingTest = false;
        });
      }
    }
  }
}

/// This screen in the web Host app, whose routes follow the `#`.
@visibleForTesting
Uri organizerMessagingBrowserUrl(Uri webApp, String organizerId) =>
    webApp.replace(
      path: '/',
      fragment: Routes.hostOrganizerMessagingScreen.path.replaceFirst(
        ':organizerId',
        Uri.encodeComponent(organizerId),
      ),
    );

/// The verification message's template values: a test invite token, the
/// public site for links, no money for amounts, and a named test for the
/// rest, so nobody takes the message for a real receipt or request.
Map<String, String> organizerMessagingTestVariables(
  HostWhatsappTemplate template,
) => {
  for (final variable in template.variableNames)
    variable: switch (variable) {
      'invite_token' => 'catch-test',
      'invite_url' ||
      'pay_link' ||
      'renew_link' => AppConfig.publicSiteUrl.toString(),
      'amount' || 'refunded_total' => '0',
      _ => '${Brand.name} test',
    },
};
