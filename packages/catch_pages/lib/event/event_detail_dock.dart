import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/actions/event_booking_controller.dart';
import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_bookings/domain/waitlist_offer_acceptance.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/organizer_supply_capabilities.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_pages/event/cross_paths_event_consent_controller.dart';
import 'package:catch_pages/event/cross_paths_event_consent_state.dart';
import 'package:catch_pages/event/event_action_keys.dart';
import 'package:catch_pages/event/event_book_sheet.dart';
import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_pages/event/event_joined_celebration_screen.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/organizer_event_checkout_controller.dart';
import 'package:catch_pages/event/widgets/event_booking_dock.dart';
import 'package:catch_pages/event/widgets/organizer_payment_method_sheet.dart';
import 'package:catch_pages/memberships/host_membership_plan_sheet.dart';
import 'package:catch_pages/memberships/host_membership_upsell_banner.dart';
import 'package:catch_payments/data/organizer_event_checkout.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The booking dock on its own, for tests and the catalog. The event page
/// resolves the same content with [EventBookingDockResolver] for its
/// screen's dock slot.
class EventDetailDock extends ConsumerStatefulWidget {
  const EventDetailDock({
    super.key,
    required this.event,
    required this.userProfile,
    required this.participation,
    this.organizerCapabilities =
        const OrganizerSupplyCapabilities.claimedManaged(),
    this.isSaved = false,
    this.isHosted = false,
    this.inviteCode,
    this.inviteLinkId,
    this.now,
    this.price,
  });

  final Event event;
  final UserProfile userProfile;
  final EventParticipation? participation;
  final OrganizerSupplyCapabilities organizerCapabilities;
  final bool isSaved;
  final bool isHosted;
  final String? inviteCode;
  final String? inviteLinkId;
  final DateTime? now;

  /// The page's price and places left. The guest's own quote replaces the
  /// amount when booking here gives one.
  final EventPagePrice? price;

  @override
  ConsumerState<EventDetailDock> createState() => _EventDetailDockState();
}

class _EventDetailDockState extends ConsumerState<EventDetailDock>
    with EventBookingDockResolver<EventDetailDock> {
  @override
  Widget build(BuildContext context) {
    final content = resolveBookingDock(widget);
    if (content == null) return const SizedBox.shrink();
    return CatchDock(
      primary: content.primary,
      secondary: content.secondary,
      summary: content.summary,
      header: content.header,
      footer: content.footer,
    );
  }
}

/// Resolves the booking dock for a screen's dock slot from the state of the
/// screen that shows it, so the provider reads stay at the route boundary.
mixin EventBookingDockResolver<W extends ConsumerStatefulWidget>
    on ConsumerState<W> {
  /// Whether the guest may be shown to others going to the event, and whether
  /// they can change that now.
  CrossPathsEventConsentSectionState resolveCrossPathsConsent(
    EventDetailDock booking,
  ) {
    final consent = catchAsyncStateFromAsyncValue(
      ref.watch(
        watchCrossPathsEventConsentProvider(
          booking.event.id,
          booking.userProfile.uid,
        ),
      ),
    );
    return crossPathsEventConsentSectionStateFrom(
      eligibleToEnable: crossPathsEventConsentEligible(
        event: booking.event,
        participation: booking.participation,
        userProfile: booking.userProfile,
        now: booking.now ?? ref.watch(appClockProvider).now(),
      ),
      loaded: consent.hasData,
      enabled: consent.value?.enabled == true,
      pending: ref
          .watch(CrossPathsEventConsentController.setConsentMutation)
          .isPending,
      unavailable: consent.hasError,
    );
  }

  /// Whether the page leads on: to the live guide where the host made one, and
  /// once the event is [over] to the people a guest who came met there.
  bool resolveCompanion(
    Event event,
    EventParticipation? participation, {
    required bool showConsumerActions,
    required bool over,
  }) {
    if (over) {
      return showConsumerActions &&
          participation?.status == EventParticipationStatus.attended;
    }
    if (!showConsumerActions || !eventDetailHoldsPlace(participation)) {
      return false;
    }
    final plan = catchAsyncStateFromAsyncValue(
      ref.watch(watchEventSuccessPlanProvider(event.id)),
    );
    return !plan.hasData || plan.value != null;
  }

  void openCompanion(BuildContext context, Event event, {required bool over}) =>
      over
      ? context.pushNamed(
          Routes.eventRecapScreen.name,
          pathParameters: {'eventId': event.id},
        )
      : context.pushNamed(
          Routes.eventSuccessCompanionScreen.name,
          pathParameters: {
            'organizerId': event.organizerId,
            'eventId': event.id,
          },
          extra: event,
        );

  /// What the booking dock [dock] describes shows, or null when there is
  /// nothing to book.
  EventDockContent? resolveBookingDock(EventDetailDock dock) {
    final EventDetailDock(
      :event,
      :userProfile,
      :participation,
      :organizerCapabilities,
      :isSaved,
      :isHosted,
      :inviteCode,
      :inviteLinkId,
      :now,
      :price,
    ) = dock;
    if (!organizerCapabilities.bookable) return null;
    final referenceNow = now ?? ref.watch(appClockProvider).now();

    final supportsPaid = ref.watch(
      eventPaidBookingSupportProvider(event.currency),
    );
    final paidSales = paidSalesInApp(event);

    final authState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = authState.isSettledData ? authState.value : null;
    final viewerState = uid == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(
              eventViewerStateProvider(event.id, uid, inviteCode: inviteCode),
            ),
          );
    if (viewerState?.isSettledData != true || uid != userProfile.uid) {
      final error = viewerState?.error ?? authState.error;
      final pending = error == null;
      void retryViewerState(String viewerId) => ref.retryFailedReads(
        error,
        composition: eventViewerStateProvider(
          event.id,
          viewerId,
          inviteCode: inviteCode,
        ),
      );
      return EventBookingDock(
        label: pending
            ? context.l10n.eventsEventViewerCheckingBooking
            : context.l10n.eventsEventViewerRetryBooking,
        price: price,
        // A guest with a place or a request is not being sold one.
        showsPrice: participation == null,
        failed: !pending,
        isLoading: pending,
        onPressed: error == null || uid == null
            ? null
            : () => retryViewerState(uid),
        errorMessage: error == null
            ? null
            : appErrorMessage(
                error,
                l10n: context.l10n,
                context: AppErrorContext.event,
              ),
      ).content;
    }
    final viewer = viewerState!.value!;

    final bookMutation = ref.watch(
      EventBookingController.bookMutation(event.id),
    );
    final cancelMutation = ref.watch(
      EventBookingController.cancelMutation(event.id),
    );
    final joinWMutation = ref.watch(
      EventBookingController.joinWaitlistMutation(event.id),
    );
    final leaveWMutation = ref.watch(
      EventBookingController.leaveWaitlistMutation(event.id),
    );
    final acceptOfferMutation = ref.watch(
      EventBookingController.acceptWaitlistOfferMutation(event.id),
    );
    final declineOfferMutation = ref.watch(
      EventBookingController.declineWaitlistOfferMutation(event.id),
    );

    final errorMutation = [
      bookMutation,
      cancelMutation,
      joinWMutation,
      leaveWMutation,
      acceptOfferMutation,
      declineOfferMutation,
    ].firstWhere((m) => m.hasError, orElse: () => bookMutation);
    final mutationError = errorMutation.hasError
        ? (errorMutation as MutationError).error
        : null;
    final dockState = eventDetailBookingDockStateFrom(
      l10n: context.l10n,
      event: event,
      userProfile: userProfile,
      participation: participation,
      isSaved: isSaved,
      isHosted: isHosted,
      currentViewer: viewer,
      now: referenceNow,
      hasInviteCode: inviteCode?.trim().isNotEmpty ?? false,
      supportsPaidBookings: supportsPaid,
      paidSeatsSoldInApp: paidSales.seats,
      paidOffersSoldInApp: paidSales.offers,
      organizerCapabilities: organizerCapabilities,
      mutationState: EventDetailBookingDockMutationState(
        bookPending: bookMutation.isPending,
        cancelPending: cancelMutation.isPending,
        joinWaitlistPending: joinWMutation.isPending,
        leaveWaitlistPending: leaveWMutation.isPending,
        acceptWaitlistOfferPending: acceptOfferMutation.isPending,
        declineWaitlistOfferPending: declineOfferMutation.isPending,
        error: mutationError,
      ),
    );

    if (!dockState.visible) return null;

    final errorMessage = dockState.error == null
        ? null
        : appErrorMessage(
            dockState.error!,
            l10n: context.l10n,
            context: AppErrorContext.event,
          );

    void handleBookingCompletion({
      required GoRouter? router,
      required NavigatorState navigator,
      required Object? paymentData,
    }) {
      _handleBookingCompletion(
        event: event,
        router: router,
        navigator: navigator,
        paymentData: paymentData,
      );
    }

    // Pays an organizer-collected seat inside a booking mutation. Book and an
    // accepted paid waitlist offer both run it, so the two cannot drift
    // apart. Prepare resumes a payment the guest already started, so backing
    // out of the method sheet or the provider leaves nothing to undo. True
    // once the guest has their place.
    Future<bool> payThroughOrganizerCheckout(
      MutationTransaction tx, {
      required GoRouter? router,
      required NavigatorState navigator,
    }) async {
      final checkout = tx.get(
        organizerEventCheckoutControllerProvider.notifier,
      );
      final session = await checkout.prepare(event: event, user: userProfile);
      if (session.admitted) {
        handleBookingCompletion(
          router: router,
          navigator: navigator,
          paymentData: checkout.alreadyBooked(session),
        );
        return true;
      }
      if (!navigator.mounted) return false;
      // A provider's checkout SDK opens on the method picked on Catch's
      // payment page, which shows the server quote, not a local price. A
      // provider's hosted page offers its own methods, so it opens directly.
      OrganizerPaymentMethod? method;
      if (session.payment.nextAction case SdkCheckoutAction(:final provider)) {
        final deadlineMillis = session.payment.refundDeadlineMillis;
        method = await showCatchBottomSheet<OrganizerPaymentMethod>(
          context: navigator.context,
          builder: (_) => OrganizerPaymentMethodSheet(
            amountPaise: session.payment.amountPaise,
            currency: session.payment.currency,
            providerLabel: CatalogPaymentProvider.values.byName(provider).label,
            refundDeadline: deadlineMillis == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(deadlineMillis),
          ),
        );
        if (method == null) return false;
      }
      final paid = await checkout.pay(
        event: event,
        user: userProfile,
        session: session,
        method: method,
      );
      // The payment return link's screen already shows it.
      if (paid == null) return false;
      handleBookingCompletion(
        router: router,
        navigator: navigator,
        paymentData: paid,
      );
      // A provider can still be confirming it; its own screen says so.
      return paid.status == PaymentStatus.completed;
    }

    Future<void> runBookAction(BuildContext context) async {
      final router = GoRouter.maybeOf(context);
      final navigator = Navigator.of(context, rootNavigator: true);
      final priceInPaise =
          viewer.quotedPriceInPaise ?? event.priceInPaiseFor(userProfile);
      // The Book sheet confirms the place; the booking path below is the
      // one the dock always ran.
      final confirmed = await showEventBookSheet(
        context,
        event: event,
        price: eventBookSheetPrice(event, priceInPaise),
        placesNote:
            dockState.priceNote ??
            (price != null && price.scarce ? price.places : null),
        phoneNumber: userProfile.phoneNumber,
        runQuestionsFor: dockState.asksRunQuestions ? userProfile : null,
      );
      if (!confirmed || !navigator.mounted) return;
      unawaited(
        EventBookingController.bookMutation(event.id).run(ref, (tx) async {
          // Paid seats in an organizer-collected event go to the organizer's
          // own provider account; free seats keep the native booking path.
          if (priceInPaise > 0 && usesOrganizerCheckout(event)) {
            return payThroughOrganizerCheckout(
              tx,
              router: router,
              navigator: navigator,
            );
          }
          final data = await tx
              .get(eventBookingControllerProvider.notifier)
              .book(
                event: event,
                user: userProfile,
                quotedPriceInPaise: viewer.quotedPriceInPaise,
                inviteCode: inviteCode,
                inviteLinkId: participation?.inviteLinkId ?? inviteLinkId,
              );
          handleBookingCompletion(
            router: router,
            navigator: navigator,
            paymentData: data,
          );
          return data == null || data.status == PaymentStatus.completed;
        }),
      );
    }

    void runAcceptWaitlistOfferAction(BuildContext context) {
      final router = GoRouter.maybeOf(context);
      final navigator = Navigator.of(context, rootNavigator: true);
      EventBookingController.acceptWaitlistOfferMutation(event.id).run(ref, (
        tx,
      ) async {
        final accepted = await tx
            .get(eventBookingControllerProvider.notifier)
            .acceptWaitlistOffer(
              event: event,
              user: userProfile,
              organizerCheckout: usesOrganizerCheckout(event),
              inviteCode: inviteCode,
              inviteLinkId: participation?.inviteLinkId ?? inviteLinkId,
            );
        switch (accepted) {
          // The accepted offer keeps its seat; a guest who backs out of
          // paying sees the same accept action again and resumes here.
          case WaitlistOfferAwaitingOrganizerPayment():
            return payThroughOrganizerCheckout(
              tx,
              router: router,
              navigator: navigator,
            );
          case WaitlistOfferBooked(:final payment):
            handleBookingCompletion(
              router: router,
              navigator: navigator,
              paymentData: payment,
            );
            return payment == null || payment.status == PaymentStatus.completed;
        }
      });
    }

    Future<void> runJoinWaitlistAction(BuildContext context) async {
      // A run asks its questions before a waitlist or a request, too: the
      // host makes pace groups from everyone they might admit.
      if (dockState.asksRunQuestions) {
        final navigator = Navigator.of(context, rootNavigator: true);
        final saved = await showEventRunQuestionsSheet(
          context,
          event: event,
          userProfile: userProfile,
        );
        if (!saved || !navigator.mounted) return;
      }
      unawaited(
        EventBookingController.joinWaitlistMutation(event.id).run(
          ref,
          (tx) => tx
              .get(eventBookingControllerProvider.notifier)
              .joinWaitlist(
                event: event,
                inviteCode: inviteCode,
                inviteLinkId: inviteLinkId,
              ),
        ),
      );
    }

    void runBookingDockAction(
      BuildContext context,
      EventDetailBookingDockAction action,
    ) {
      // What failed before says nothing about what the guest does now.
      for (final mutation in [
        EventBookingController.bookMutation(event.id),
        EventBookingController.cancelMutation(event.id),
        EventBookingController.joinWaitlistMutation(event.id),
        EventBookingController.leaveWaitlistMutation(event.id),
        EventBookingController.acceptWaitlistOfferMutation(event.id),
        EventBookingController.declineWaitlistOfferMutation(event.id),
      ]) {
        if (ref.read(mutation).hasError) mutation.reset(ref);
      }
      switch (action) {
        case EventDetailBookingDockAction.none:
          return;
        case EventDetailBookingDockAction.book:
          unawaited(runBookAction(context));
          return;
        case EventDetailBookingDockAction.cancelBooking:
          final booking = participation;
          EventBookingController.cancelMutation(event.id).run(
            ref,
            (tx) async => booking != null && isOrganizerBooking(booking)
                // Refunded from the organizer's account at the current quote.
                ? tx
                      .get(organizerEventCheckoutControllerProvider.notifier)
                      .cancel(event: event, participation: booking)
                : tx
                      .get(eventBookingControllerProvider.notifier)
                      .cancelBooking(event: event),
          );
          return;
        case EventDetailBookingDockAction.joinWaitlist:
          unawaited(runJoinWaitlistAction(context));
          return;
        case EventDetailBookingDockAction.leaveWaitlist:
          EventBookingController.leaveWaitlistMutation(event.id).run(
            ref,
            (tx) => tx
                .get(eventBookingControllerProvider.notifier)
                .leaveWaitlist(event: event),
          );
          return;
        case EventDetailBookingDockAction.acceptWaitlistOffer:
          runAcceptWaitlistOfferAction(context);
          return;
        case EventDetailBookingDockAction.openExternalBooking:
          final uri = event.externalBookingUri;
          if (uri == null) return;
          // Tracked as Explore tracks an imported event's outbound link.
          final platform = event.externalBooking!.provider;
          ref
              .read(appAnalyticsProvider)
              .logEvent(
                AnalyticsEvents.exploreEventOpened,
                parameters: {
                  AnalyticsParameters.eventId: event.id,
                  AnalyticsParameters.exploreSource: context
                      .l10n
                      .exploreExploreScreenVisiblecopyExternalSupply,
                  AnalyticsParameters.activityKind: event.activityKind.name,
                  AnalyticsParameters.availabilityStatus: context
                      .l10n
                      .exploreExploreScreenVisiblecopyExternalOutbound,
                  context.l10n.exploreExploreScreenVisiblecopyExternalPlatform:
                      externalBookingProviderToJson(platform),
                },
              );
          unawaited(ref.read(externalLinkControllerProvider).openExternal(uri));
          return;
        case EventDetailBookingDockAction.declineWaitlistOffer:
          EventBookingController.declineWaitlistOfferMutation(event.id).run(
            ref,
            (tx) => tx
                .get(eventBookingControllerProvider.notifier)
                .declineWaitlistOffer(event: event),
          );
          return;
      }
    }

    final quoted = dockState.price;
    return EventBookingDock(
      buttonKey: _buttonKeyFor(dockState.buttonKey),
      label: dockState.label,
      action: dockState.primaryAction,
      onPressed: dockState.isPrimaryActionEnabled
          ? () => runBookingDockAction(context, dockState.primaryAction)
          : null,
      isLoading: dockState.isLoading,
      secondary: dockState.secondaryAction == EventDetailBookingDockAction.none
          ? null
          : CatchDockAction(
              label: context.l10n.eventsEventDetailCtaLabelDecline,
              loading: dockState.isSecondaryLoading,
              onPressed: dockState.isSecondaryActionEnabled
                  ? () =>
                        runBookingDockAction(context, dockState.secondaryAction)
                  : null,
            ),
      showsPrice:
          dockState.leadingKind == EventDetailBookingDockLeadingKind.price,
      approved: viewer.review == EventViewerReview.approved,
      price: quoted == null
          ? price
          : EventPagePrice(
              label: quoted,
              unit: viewer.quotedPriceInPaise == 0 ? null : price?.unit,
              places: dockState.priceNote ?? price?.places,
              scarce: dockState.priceNote == null && (price?.scarce ?? false),
            ),
      note: dockState.note,
      errorMessage: errorMessage,
      footnote: dockState.membershipNote,
      upsell: switch (dockState.membershipOffer) {
        final offer? => HostMembershipUpsellBanner(
          offer: offer,
          currency: event.currency,
          onJoin: () => showHostMembershipPlanSheet(
            context,
            organizerId: viewer.organizerId,
            planId: offer.planId,
            currency: event.currency,
          ),
        ),
        null => null,
      },
    ).content;
  }

  Key? _buttonKeyFor(EventDetailBookingDockButtonKey? buttonKey) {
    return switch (buttonKey) {
      EventDetailBookingDockButtonKey.book => EventActionKeys.bookButton,
      EventDetailBookingDockButtonKey.cancelBooking =>
        EventActionKeys.cancelBookingButton,
      EventDetailBookingDockButtonKey.joinWaitlist =>
        EventActionKeys.joinWaitlistButton,
      null => null,
    };
  }

  void _handleBookingCompletion({
    required Event event,
    required GoRouter? router,
    required NavigatorState navigator,
    required Object? paymentData,
  }) {
    if (paymentData != null) {
      if (router == null) return;
      unawaited(
        router.pushNamed(
          Routes.paymentConfirmationScreen.name,
          extra: paymentData,
        ),
      );
      return;
    }

    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (routeContext) => EventJoinedCelebrationScreen(
            event: event,
            onViewEvent: () => Navigator.of(routeContext).pop(),
            onBackHome: () {
              Navigator.of(routeContext).pop();
              router?.goNamed(Routes.dashboardScreen.name);
            },
          ),
        ),
      ),
    );
  }
}
