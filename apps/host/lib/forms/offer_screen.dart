import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/private_event_setup_view.dart';
import 'package:catch_events/data/read_models/host_event_setup_view_reads.dart';
import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/domain/forms/host_event_offer.dart';
import 'package:catch_forms/domain/forms/host_form_admission.dart';
import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/forms/forms_controller.dart';
import 'package:catch_host_app/forms/host_event_offer_controller.dart';
import 'package:catch_host_app/forms/host_event_offer_workspace_controller.dart';
import 'package:catch_host_app/forms/host_form_admission_controller.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_form_response_query_controller.dart';
import 'package:catch_host_app/forms/host_manual_payment_review_controller.dart';
import 'package:catch_host_app/forms/offer_body.dart';
import 'package:catch_host_app/forms/offer_payment_request_controller.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/experimental/scope.dart';

part 'offer_frame.dart';

/// Offering one person a place at an event.
///
/// Mounts the offer workspace for the signed-in manager and this response:
/// it lists the organizer's events, prepares the offer from the chosen
/// event's terms, sends it through the existing offer command, prepares the
/// WhatsApp message, records a manual payment check and lets the person in
/// through the existing admission command. The workspace is owned by this
/// route, so pending work is disposed with it.
class HostOfferScreen extends ConsumerStatefulWidget {
  const HostOfferScreen({
    super.key,
    required this.organizerId,
    required String this.responseId,
    this.recipientLabel,
  }) : formId = null,
       query = null;

  /// Offering the people chosen in a response query: one offer each, for
  /// up to 25 people, on the same event. Opened without its query (a typed
  /// link), it says nobody was chosen and leads to the form's responses.
  const HostOfferScreen.query({
    super.key,
    required this.organizerId,
    required String this.formId,
    required this.query,
  }) : responseId = null,
       recipientLabel = null;

  final String organizerId;
  final String? responseId;

  /// The form whose answers were queried, for a selection.
  final String? formId;

  /// The query whose chosen answers the offer goes to.
  final HostResponseQueryController? query;

  /// The name from the answer the offer was opened from; fresh reads still
  /// decide whether this person can be offered.
  final String? recipientLabel;

  @override
  ConsumerState<HostOfferScreen> createState() => _HostOfferScreenState();
}

class _HostOfferScreenState extends ConsumerState<HostOfferScreen> {
  String? _accountId;
  bool _accountLost = false;

  /// An event made from this offer, offered as soon as it is ready.
  HostOfferEventTarget? _created;
  bool _creating = false;

  bool _current(String accountId) =>
      mounted &&
      !_accountLost &&
      _accountId == accountId &&
      ref.read(uidProvider).asData?.value == accountId &&
      ref.read(firebaseAuthProvider).currentUser?.uid == accountId;

  /// Makes a new event, waits for its setup to be written, checks it is
  /// still this organizer's active event and (for a selection) that the
  /// chosen answers did not change, then offers it.
  Future<void> _createEvent() async {
    final account = _accountId;
    final query = widget.query;
    final selection = query?.selectionIntent;
    if (_creating || account == null || !_current(account)) return;
    final setupViews = ref.read(hostEventSetupViewReadsProvider);
    _creating = true;
    try {
      final eventId = await context.pushNamed<String>(
        Routes.hostCreateEventScreen.name,
        pathParameters: {'organizerId': widget.organizerId},
        extra: const HostCreateEventRouteArguments(
          returnToResponsesOnSave: true,
        ),
      );
      if (eventId == null || !_current(account)) return;
      if (query != null &&
          (selection == null ||
              !await query.revalidateSelection(
                ids: selection.ids,
                resultHash: selection.resultHash,
              ))) {
        throw StateError('Response selection changed.');
      }
      // The server writes the new event's setup view just after create.
      final summary = await firstCompleteSetupView(
        setupViews.watch(organizerId: widget.organizerId, eventId: eventId),
      );
      if (!_current(account)) return;
      if (summary.organizerId != widget.organizerId ||
          summary.eventId != eventId ||
          summary.status != 'active') {
        throw StateError('Event changed.');
      }
      final current = query?.selectionIntent;
      if (selection != null &&
          (current?.resultHash != selection.resultHash ||
              current!.ids.join('\u0000') != selection.ids.join('\u0000'))) {
        throw StateError('Response selection changed.');
      }
      final created = HostOfferEventTarget(
        eventId: summary.eventId,
        name: summary.name,
        startTime: DateTime.fromMillisecondsSinceEpoch(summary.startTimeMillis),
        timezone: summary.timezone,
        publicationState: 'private',
        setupRevision: summary.setupRevision,
      );
      if (mounted) setState(() => _created = created);
    } on Object catch (error) {
      if (mounted && _current(account)) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.event,
        );
      }
    } finally {
      _creating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = account.isSettledData ? account.value : null;
    final liveUid = ref.watch(firebaseAuthProvider).currentUser?.uid;
    if (_accountId != null && (uid != _accountId || liveUid != _accountId)) {
      _accountLost = true;
    }
    // Nobody was picked: a typed link carries no answers with it.
    final chosen =
        widget.responseId != null ||
        (widget.query != null &&
            (_accountId != null || widget.query!.selectionIntent != null));
    if (_accountLost || uid == null || uid != liveUid || !chosen) {
      final l10n = context.l10n;
      final formId = widget.formId;
      final Widget body;
      if (account.error case final error? when uid == null) {
        body = CatchLocalizedErrorState(
          error,
          title: l10n.loadFailedThisOffer,
          context: AppErrorContext.forms,
          onRetry: () => ref.invalidate(uidProvider),
        );
      } else if (_accountId == null && !account.isSettledData) {
        body = const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        );
      } else if (!account.isSettledData || uid != liveUid) {
        body = CatchPageBody.screen(
          child: CatchStatusState.working(
            key: const ValueKey<String>('host-offer-switching'),
            title: l10n.emptyOfferSwitchingAccountsTitle,
            message: l10n.emptyOfferSwitchingAccountsBody,
          ),
        );
      } else if (uid == null) {
        body = CatchErrorState(
          title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
          message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
          retryLabel: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
          onRetry: () => context.go(Routes.authScreen.path),
        );
      } else if (_accountLost || formId == null) {
        // The other account's offer never carries on under this one.
        body = CatchPageBody.screen(
          child: CatchEmptyState.because(
            key: const ValueKey<String>('host-offer-other-account'),
            CatchEmptyReason.gone(
              title: l10n.emptyOfferOtherAccountTitle,
              message: l10n.emptyOfferOtherAccountBody,
              back: CatchEmptyAction(
                label: l10n.emptyAutomationWhichFormAction,
                onPressed: () => context.goNamed(
                  Routes.hostFormsLegacyScreen.name,
                  queryParameters: {'organizerId': widget.organizerId},
                ),
              ),
            ),
            icon: CatchIcons.people,
          ),
        );
      } else {
        body = CatchPageBody.screen(
          child: CatchEmptyState.because(
            key: const ValueKey<String>('host-offer-nobody-chosen'),
            CatchEmptyReason.needsFirst(
              title: l10n.emptyOfferNobodyChosenTitle,
              message: l10n.emptyOfferNobodyChosenBody,
              action: CatchEmptyAction(
                label: l10n.emptyOfferNobodyChosenAction,
                onPressed: () => context.goNamed(
                  Routes.hostFormBuilderScreen.name,
                  pathParameters: {'formId': formId},
                  queryParameters: {
                    'organizerId': widget.organizerId,
                    'view': 'responses',
                  },
                ),
              ),
            ),
            icon: CatchIcons.people,
          ),
        );
      }
      return CatchRoot(
        child: CatchScreen(
          topBar: hostOfferTopBar(
            l10n,
            widget.recipientLabel,
            count: widget.query?.selectionIntent?.ids.length,
          ),
          body: body,
        ),
      );
    }
    _accountId = uid;
    final query = widget.query;
    final offers = (
      accountId: uid,
      organizerId: widget.organizerId,
      sourceId: query ?? widget.responseId!,
    );
    ref.watch(hostEventOfferControllerProvider(offers));
    final created = _created;
    final scope = (
      offers: offers,
      query: query,
      responseId: widget.responseId,
      initialEventId: created?.eventId,
      initialTargetId: created?.eventId,
      initialTargetRevision: created?.setupRevision,
    );
    final gateways = ref.read(hostOfferGatewaysProvider);
    final gateway = gateways.offers;
    final reads = gateways.reads;
    return _HostOfferScope(
      scope: scope,
      recipient: widget.recipientLabel,
      onCreateEvent: _createEvent,
      creatingEvent: _creating,
      dependencies: HostEventOfferWorkspaceDependencies(
        organizerId: widget.organizerId,
        accountId: uid,
        queryController: query,
        initialEventTarget: created,
        responseId: widget.responseId,
        offerScope: offers,
        watchOffers: reads.watchOffers,
        watchOffer: reads.watchOffer,
        prepareHandoff: gateway.prepareHandoff,
        copyMessage: (text) =>
            ref.read(clipboardControllerProvider).copyText(text),
        openHandoff: (uri) =>
            ref.read(externalLinkControllerProvider).openExternal(uri),
        targets: gateways.targets,
        getResponseDetail: (id) =>
            ref.read(hostFormResponseReadBackProvider(widget.organizerId))(id),
        isResponseReviewed: (detail) async {
          final id = detail.applicationId;
          if (id == null) return true;
          final application = await ref.readFirstValue(
            hostApplicationDetailProvider(widget.organizerId, id).future,
          );
          return application.reviewStatus ==
                  HostApplicationReviewStatus.approved &&
              application.dataAccessState != 'revokedParticipantGrant';
        },
        openResponseForConversion: (id) => context.pushNamed<void>(
          Routes.hostResponseOfferReviewScreen.name,
          pathParameters: {'responseId': id},
          queryParameters: {
            ...GoRouterState.of(context).uri.queryParameters,
            'organizerId': widget.organizerId,
            if (query != null) '_parentQueryFormId': widget.formId!,
          },
          extra: query,
        ),
        openEventSettings: (eventId) => context.pushNamed<void>(
          query == null
              ? Routes.hostResponseOfferPreferencesScreen.name
              : Routes.hostResponseQueryOfferPreferencesScreen.name,
          pathParameters: {
            'eventId': eventId,
            if (query == null)
              'responseId': widget.responseId!
            else
              'formId': widget.formId!,
          },
          queryParameters: {
            ...GoRouterState.of(context).uri.queryParameters,
            'organizerId': widget.organizerId,
          },
          extra: query,
        ),
        now: DateTime.now,
      ),
    );
  }
}

/// The offer's top bar: Offer a place, to whom (or to how many people),
/// and Close.
CatchTopBar hostOfferTopBar(
  AppLocalizations l10n,
  String? recipient, {
  int? count,
}) => CatchTopBar(
  variant: CatchTopBarVariant.tool,
  title: l10n.hostFormsOfferTitle,
  kicker: recipient != null
      ? l10n.hostFormsOfferTo(name: recipient)
      : count != null
      ? l10n.hostEventOfferChooseForRecipients(count: count)
      : null,
  back: CatchTopBarBack(label: l10n.hostFormsClose, close: true),
);

/// Owns the offer workspace for this route: the workspace and its
/// dependencies are overridden here, so pending work is disposed with it.
class _HostOfferScope extends StatelessWidget {
  const _HostOfferScope({
    required this.scope,
    required this.dependencies,
    required this.onCreateEvent,
    required this.creatingEvent,
    this.recipient,
  });

  final HostEventOfferWorkspaceScope scope;
  final HostEventOfferWorkspaceDependencies dependencies;
  final VoidCallback onCreateEvent;
  final bool creatingEvent;
  final String? recipient;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      hostEventOfferWorkspaceControllerProvider.overrideWith2(
        (_) => HostEventOfferWorkspaceController(),
      ),
      hostEventOfferWorkspaceDependenciesProvider.overrideWith(
        (ref, _) => dependencies,
      ),
    ],
    child: _HostOfferFrame(
      key: ValueKey(scope),
      scope: scope,
      recipient: recipient,
      onCreateEvent: onCreateEvent,
      creatingEvent: creatingEvent,
    ),
  );
}

/// The offer frame inside the route's workspace scope: it watches the
/// workspace, the payment check and the admission, and draws the screen.
@Dependencies([HostEventOfferWorkspaceController])
class _HostOfferFrame extends ConsumerStatefulWidget {
  const _HostOfferFrame({
    super.key,
    required this.scope,
    required this.onCreateEvent,
    required this.creatingEvent,
    this.recipient,
  });

  final HostEventOfferWorkspaceScope scope;
  final VoidCallback onCreateEvent;
  final bool creatingEvent;
  final String? recipient;

  @override
  ConsumerState<_HostOfferFrame> createState() => _HostOfferFrameState();
}

class _HostOfferFrameState extends ConsumerState<_HostOfferFrame> {
  String _reference = '';
  String _manualNote = '';
  bool _bankChecked = false;

  /// The admission session already checked on open, so a new session (a
  /// new offer revision) is checked again once.
  HostFormAdmissionSession? _checked;

  HostEventOfferWorkspaceController get _workspace => ref.read(
    hostEventOfferWorkspaceControllerProvider(widget.scope).notifier,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_workspace.start());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = widget.scope;
    final topBar = hostOfferTopBar(
      l10n,
      widget.recipient,
      count: scope.query?.selectionIntent?.ids.length,
    );
    final ws = ref.watch(hostEventOfferWorkspaceControllerProvider(scope));
    final offer = ws.selectedOffer;
    final manualApplies = offer != null && _manualApplies(offer);
    final manualScope =
        manualApplies &&
            ws.referenceRequestId != null &&
            ws.reviewRequestId != null
        ? (
            offers: scope.offers,
            offer: offer,
            referenceRequestId: ws.referenceRequestId!,
            reviewRequestId: ws.reviewRequestId!,
          )
        : null;
    final manual = manualScope == null
        ? null
        : ref.watch(hostManualPaymentReviewControllerProvider(manualScope));
    if (manualScope != null) {
      ref.listen(hostManualPaymentReviewControllerProvider(manualScope), (
        previous,
        next,
      ) {
        final updated = next.updatedOffer;
        if (updated != null && updated != previous?.updatedOffer) {
          _workspace.manualUpdated(updated);
        }
      });
    }
    final responseId = ws.selectedResponseId;
    final accountId = scope.offers.accountId;
    final session =
        offer != null &&
            offer.effectiveStatus == HostOfferStatus.offered &&
            responseId != null &&
            accountId != null
        ? hostFormAdmissionSession(
            accountId,
            HostFormAdmissionScope.fromOffer(offer, responseId: responseId),
          )
        : null;
    final admission = session == null
        ? null
        : ref.watch(hostFormAdmissionControllerProvider(session));
    // An offered person's place is checked as soon as their offer opens.
    if (session != null &&
        session != _checked &&
        admission != null &&
        !admission.busy &&
        admission.preview == null &&
        admission.pending == null &&
        admission.receipt == null) {
      _checked = session;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref
              .read(hostFormAdmissionControllerProvider(session).notifier)
              .review(),
        );
      });
    }
    final version = offer == null ? null : _requestVersion(offer);
    final state = _state(
      l10n,
      ws,
      manual,
      admission,
      version == null ? null : _paymentRequest(version),
    );
    return CatchRoot(
      child: CatchScreen(
        topBar: topBar,
        body: HostOfferBody(
          state: state,
          bankChecked: _bankChecked,
          onChoose: (event) {
            final target = ws.events
                .where((target) => target.eventId == event.id)
                .firstOrNull;
            if (target != null) unawaited(_workspace.choose(target));
          },
          onLoadMoreEvents: () => unawaited(_workspace.loadEvents()),
          onAddToPeople: (id) => unawaited(_workspace.returnForConversion(id)),
          onOpenSettings: () => unawaited(_workspace.openSettings()),
          onPersonalLink: _workspace.setPersonalLink,
          onOpenExisting: (item) => unawaited(_workspace.selectExisting(item)),
          onPrepareMessage: () =>
              unawaited(_workspace.prepareSelectedHandoff()),
          onOpenWhatsapp: () => unawaited(_workspace.openPreparedWhatsapp()),
          onCopyMessage: () => unawaited(_workspace.copyPreparedHandoff()),
          onSendRequest: version == null
              ? () {}
              : () => unawaited(_sendRequest(version)),
          onReference: (value) => setState(() => _reference = value),
          onManualNote: (value) => _manualNote = value,
          onBankChecked: (value) => setState(() => _bankChecked = value),
          onAdmit: session == null
              ? () {}
              : () => unawaited(_admit(session, state.selected?.admission)),
          onRetry: () => unawaited(_workspace.retry()),
          onChangeEvent: _workspace.changeEvent,
          onCreateEvent: widget.onCreateEvent,
          onRefreshOffers: () => unawaited(_workspace.refreshOffers()),
          onCloseExisting: _workspace.closeExisting,
        ),
        dock: _dock(l10n, ws, state, manualScope, manual),
      ),
    );
  }

  CatchDock _dock(
    AppLocalizations l10n,
    HostEventOfferWorkspaceState ws,
    HostOfferState state,
    HostManualPaymentReviewScope? manualScope,
    HostManualPaymentReviewState? manual,
  ) {
    final cancel = CatchDockAction(
      label: state.canCancel
          ? l10n.hostFormsOfferStop
          : l10n.hostFormsOfferCancel,
      onPressed: state.canCancel
          ? _workspace.cancelPreparation
          : () => Navigator.of(context).maybePop(),
    );
    final selected = state.selected;
    final payment = selected?.manual;
    if (manualScope != null && manual != null && payment != null) {
      final controller = ref.read(
        hostManualPaymentReviewControllerProvider(manualScope).notifier,
      );
      final busy =
          manual.busy || manual.checkingPending || !manual.actorAvailable;
      if (manual.pendingMutation case final pending?) {
        return CatchDock(
          primary: CatchDockAction(
            // The saved mutation names what is being retried.
            label: pending.kind == HostOfferMutationKind.recordEvidence.name
                ? l10n.hostEventOfferRecordReference
                : pending.decision == HostManualPaymentStatus.rejected.name
                ? l10n.hostEventOfferRejectReference
                : l10n.hostEventOfferAttestReceived,
            loading: busy,
            onPressed: busy ? null : () => unawaited(controller.retry()),
          ),
        );
      }
      switch (payment.status) {
        case HostManualPaymentStatus.none:
          return CatchDock(
            primary: CatchDockAction(
              label: l10n.hostFormsOfferPaymentRecord,
              loading: busy,
              onPressed: busy || _reference.trim().isEmpty
                  ? null
                  : () => unawaited(controller.recordReference(_reference)),
            ),
          );
        case HostManualPaymentStatus.evidenceSubmitted:
          final deciding = busy || manual.pendingDecision != null;
          return CatchDock(
            primary: CatchDockAction(
              label: l10n.hostFormsOfferPaymentAttest,
              loading: busy,
              onPressed: deciding || !_bankChecked
                  ? null
                  : () => unawaited(
                      controller.review(
                        decision: HostManualPaymentStatus.hostAttestedReceived,
                        note: _manualNote,
                        bankReceiptChecked: _bankChecked,
                      ),
                    ),
            ),
            secondary: CatchDockAction(
              label: l10n.hostFormsOfferPaymentReject,
              onPressed: deciding
                  ? null
                  : () => unawaited(
                      controller.review(
                        decision: HostManualPaymentStatus.rejected,
                        note: _manualNote,
                        bankReceiptChecked: _bankChecked,
                      ),
                    ),
            ),
          );
        case HostManualPaymentStatus.hostAttestedReceived ||
            HostManualPaymentStatus.rejected:
          break;
      }
    }
    switch (state.stage) {
      case HostOfferStage.review:
        // Preview checks the offer with the server first; only then does
        // the dock send it, under the request id it was checked with.
        return CatchDock(
          primary: CatchDockAction(
            label: state.previewed
                ? l10n.hostFormsOfferSend
                : l10n.hostEventOfferPreview,
            loading: ws.loading,
            onPressed: ws.loading || state.sent
                ? null
                : () => unawaited(state.previewed ? _commit(ws) : _preview(ws)),
          ),
          secondary: cancel,
        );
      case HostOfferStage.personalLinks:
        return CatchDock(
          primary: CatchDockAction(
            label: l10n.hostFormsOfferNext,
            loading: ws.loading,
            onPressed: ws.loading
                ? null
                : () => unawaited(_workspace.previewPersonal()),
          ),
          secondary: cancel,
        );
      case HostOfferStage.selected:
        return CatchDock(
          primary: CatchDockAction(
            label: l10n.hostFormsOfferDone,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        );
      case HostOfferStage.loading ||
          HostOfferStage.events ||
          HostOfferStage.needsContact ||
          HostOfferStage.needsSettings ||
          HostOfferStage.existing:
        return CatchDock(
          primary: CatchDockAction(label: l10n.hostFormsOfferSend),
          secondary: cancel,
        );
    }
  }

  /// Checks the ready offer with the server, without sending it.
  Future<void> _preview(HostEventOfferWorkspaceState ws) async {
    final draft = ws.draft;
    final configuration = ws.configuration;
    if (draft == null || configuration == null) return;
    await ref
        .read(hostEventOfferControllerProvider(widget.scope.offers).notifier)
        .preview(
          draft: draft,
          now: DateTime.now(),
          eventStartsAt: configuration.startsAt,
        );
  }

  /// Sends the checked offer under its saved request id; a failed send
  /// retries with the same id.
  Future<void> _commit(HostEventOfferWorkspaceState ws) async {
    final requestId = ws.commitRequestId;
    if (requestId == null) return;
    await ref
        .read(hostEventOfferControllerProvider(widget.scope.offers).notifier)
        .commit(requestId);
  }

  Future<void> _admit(
    HostFormAdmissionSession session,
    HostOfferAdmission? admission,
  ) async {
    final controller = ref.read(
      hostFormAdmissionControllerProvider(session).notifier,
    );
    switch (admission?.phase) {
      case HostOfferAdmissionPhase.again:
        await controller.reviewAgain();
      case HostOfferAdmissionPhase.saved ||
          HostOfferAdmissionPhase.ready ||
          HostOfferAdmissionPhase.keep:
        await controller.confirm();
        if (!mounted) return;
        if (ref.read(hostFormAdmissionControllerProvider(session)).receipt !=
            null) {
          await _workspace.refreshOffers();
        }
      case HostOfferAdmissionPhase.check ||
          HostOfferAdmissionPhase.done ||
          null:
        await controller.review();
    }
  }

  static HostOfferEvent _event(HostOfferEventTarget target) => HostOfferEvent(
    id: target.eventId,
    name: target.name,
    startsAt: target.startTime,
  );

  /// The payment request for [version], or null where there is nothing to
  /// show: it is still being read, the platform sends none, or the server
  /// refuses this offer. The host's own message above covers each of those.
  HostOfferRequestView? _paymentRequest(HostOfferVersion version) {
    final request = catchAsyncStateFromAsyncValue(
      ref.watch(hostOfferPaymentRequestControllerProvider(version)),
    ).value;
    final mutation = ref.watch(
      HostOfferPaymentRequestController.sendMutation(version),
    );
    if (request == null || !request.available) return null;
    return HostOfferRequestView(
      request: request,
      sending: mutation is MutationPending,
      failed: mutation is MutationError,
    );
  }

  Future<void> _sendRequest(HostOfferVersion version) async {
    try {
      await HostOfferPaymentRequestController.sendMutation(version).run(
        ref,
        (tx) => tx
            .get(hostOfferPaymentRequestControllerProvider(version).notifier)
            .send(),
      );
    } on Object {
      // The section shows the failure and keeps its button.
    }
  }

  /// The offer a payment request is about: one paid outside the checkout
  /// with no payment recorded yet.
  static HostOfferVersion? _requestVersion(HostEventOffer offer) {
    final paid = offer.manualPayment.status;
    if (!_manualApplies(offer) ||
        paid != HostManualPaymentStatus.none &&
            paid != HostManualPaymentStatus.rejected) {
      return null;
    }
    return (
      offerId: offer.offerId,
      organizerId: offer.organizerId,
      eventId: offer.eventId,
      contactId: offer.contactId,
      revision: offer.revision,
      generation: offer.generation,
    );
  }

  static bool _manualApplies(HostEventOffer offer) {
    final payment = offer.paymentSnapshot;
    return offer.effectiveStatus == HostOfferStatus.offered &&
        payment != null &&
        payment.expectedAmountMinor > 0 &&
        const {
          'manualInstructions',
          'reusablePage',
          'personalRequest',
        }.contains(payment.collectionMode);
  }
}
