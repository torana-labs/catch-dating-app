import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/actions/event_booking_controller.dart';
import 'package:catch_dating_app/contexts/bookings/data/event_viewer_state_provider.dart';
import 'package:catch_dating_app/contexts/bookings/domain/event_participation.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/pages/event/event_action_keys.dart';
import 'package:catch_dating_app/pages/event/event_book_sheet.dart';
import 'package:catch_dating_app/pages/event/event_detail_screen_state.dart';
import 'package:catch_dating_app/pages/event/event_joined_celebration_screen.dart';
import 'package:catch_dating_app/pages/event/organizer_event_checkout_controller.dart';
import 'package:catch_dating_app/pages/event/widgets/organizer_payment_method_sheet.dart';
import 'package:catch_dating_app/pages/memberships/host_membership_plan_sheet.dart';
import 'package:catch_dating_app/pages/memberships/host_membership_upsell_banner.dart';
import 'package:catch_kernel/organizer_supply_capabilities.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/organizer_event_checkout.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What a booking dock shows: its action and the lines around it. A screen
/// puts it in the [CatchDock] of its dock slot.
@immutable
class EventDockContent {
  const EventDockContent({
    required this.primary,
    this.summary,
    this.header,
    this.footer,
  });

  final CatchDockAction primary;
  final Widget? summary;
  final Widget? header;
  final Widget? footer;
}

class EventBookingDock extends StatelessWidget {
  const EventBookingDock({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingContent,
    this.buttonKey,
    this.isLoading = false,
    this.buttonAccentColor,
    this.catchLine,
    this.catchLineAccent,
    this.footnote,
    this.errorMessage,
    this.upsell,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? leadingContent;
  final Key? buttonKey;
  final bool isLoading;
  final Color? buttonAccentColor;
  final String? catchLine;
  final Color? catchLineAccent;
  final String? footnote;
  final String? errorMessage;

  /// Paid membership offer shown above the dock when it would help.
  final Widget? upsell;

  /// What this dock shows, for a screen's dock slot.
  EventDockContent get content {
    final error = errorMessage;
    final catchLine = this.catchLine;
    final footnote = this.footnote;
    final header = [
      ?upsell,
      if (error != null) CatchBanner.error(message: error),
      if (catchLine != null)
        CatchText(
          catchLine,
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.secondary,
          align: TextAlign.center,
          maxLines: 1,
        ),
    ];
    return EventDockContent(
      primary: CatchDockAction(
        key: buttonKey,
        label: label,
        onPressed: onPressed,
        loading: isLoading,
        accentColor: buttonAccentColor,
      ),
      summary: leadingContent,
      header: header.isEmpty
          ? null
          : CatchStack(gap: CatchStackGap.g8, children: header),
      footer: footnote == null
          ? null
          : CatchText(
              footnote,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.tertiary,
              align: TextAlign.center,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = this.content;
    return CatchDock(
      primary: content.primary,
      summary: content.summary,
      header: content.header,
      footer: content.footer,
    );
  }
}

/// The booking dock on its own, for tests and the catalog. The event page
/// resolves the same content with [EventBookingDockResolver] for its
/// screen's dock slot.
class EventDetailDock extends ConsumerStatefulWidget {
  const EventDetailDock({
    super.key,
    required this.event,
    required this.userProfile,
    required this.organizerId,
    required this.participation,
    this.organizerCapabilities =
        const OrganizerSupplyCapabilities.claimedManaged(),
    this.isSaved = false,
    this.isHosted = false,
    this.isOrganizerMember = false,
    this.inviteCode,
    this.inviteLinkId,
    this.now,
  });

  final Event event;
  final UserProfile userProfile;
  final String organizerId;
  final EventParticipation? participation;
  final OrganizerSupplyCapabilities organizerCapabilities;
  final bool isSaved;
  final bool isHosted;
  final bool isOrganizerMember;
  final String? inviteCode;
  final String? inviteLinkId;
  final DateTime? now;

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
    ) = dock;
    if (!organizerCapabilities.bookable) return null;
    final activity = ActivityPalette.resolve(context, event.activityKind);
    final bookingAccent = activity.accent;
    final referenceNow = now ?? ref.watch(appClockProvider).now();

    final supportsPaid = ref.watch(
      eventPaidBookingSupportProvider(event.currency),
    );
    // INR seats are sold only through the organizer's own Razorpay checkout;
    // Catch never collects them, so other INR paid seats are unavailable.
    final inr = event.currency.trim().toUpperCase() == 'INR';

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
        isLoading: pending,
        onPressed: pending || uid == null ? null : () => retryViewerState(uid),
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

    final bookMutation = ref.watch(EventBookingController.bookMutation);
    final cancelMutation = ref.watch(EventBookingController.cancelMutation);
    final joinWMutation = ref.watch(
      EventBookingController.joinWaitlistMutation,
    );
    final leaveWMutation = ref.watch(
      EventBookingController.leaveWaitlistMutation,
    );
    final acceptOfferMutation = ref.watch(
      EventBookingController.acceptWaitlistOfferMutation,
    );
    final declineOfferMutation = ref.watch(
      EventBookingController.declineWaitlistOfferMutation,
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
      paidSeatsSoldInApp: !inr || usesOrganizerCheckout(event),
      paidOffersSoldInApp: !inr,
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
        placesNote: dockState.priceNote,
        phoneNumber: userProfile.phoneNumber,
        runQuestionsFor: dockState.asksRunQuestions ? userProfile : null,
      );
      if (!confirmed || !navigator.mounted) return;
      unawaited(
        EventBookingController.bookMutation.run(ref, (tx) async {
          // Paid seats in an organizer-collected event go to the organizer's
          // own provider account; free seats keep the native booking path.
          if (priceInPaise > 0 && usesOrganizerCheckout(event)) {
            final checkout = tx.get(
              organizerEventCheckoutControllerProvider.notifier,
            );
            final session = await checkout.prepare(
              event: event,
              user: userProfile,
            );
            if (!session.admitted) {
              if (!navigator.mounted) return;
              // Razorpay opens on the method picked on Catch's payment page,
              // which shows the server quote, not a local price. A provider's
              // hosted page offers its own methods, so it opens directly.
              OrganizerPaymentMethod? method;
              if (session.payment.nextAction is RazorpayCheckoutAction) {
                final deadlineMillis = session.payment.refundDeadlineMillis;
                method = await showCatchBottomSheet<OrganizerPaymentMethod>(
                  context: navigator.context,
                  builder: (_) => OrganizerPaymentMethodSheet(
                    amountPaise: session.payment.amountPaise,
                    currency: session.payment.currency,
                    refundDeadline: deadlineMillis == null
                        ? null
                        : DateTime.fromMillisecondsSinceEpoch(deadlineMillis),
                  ),
                );
                if (method == null) return;
              }
              final paid = await checkout.pay(
                event: event,
                user: userProfile,
                session: session,
                method: method,
              );
              handleBookingCompletion(
                router: router,
                navigator: navigator,
                paymentData: paid,
              );
              return;
            }
            handleBookingCompletion(
              router: router,
              navigator: navigator,
              paymentData: checkout.alreadyBooked(session),
            );
            return;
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
        }),
      );
    }

    void runAcceptWaitlistOfferAction(BuildContext context) {
      final router = GoRouter.maybeOf(context);
      final navigator = Navigator.of(context, rootNavigator: true);
      EventBookingController.acceptWaitlistOfferMutation.run(ref, (tx) async {
        final data = await tx
            .get(eventBookingControllerProvider.notifier)
            .acceptWaitlistOffer(
              event: event,
              user: userProfile,
              inviteCode: inviteCode,
              inviteLinkId: participation?.inviteLinkId ?? inviteLinkId,
            );
        handleBookingCompletion(
          router: router,
          navigator: navigator,
          paymentData: data,
        );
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
        EventBookingController.joinWaitlistMutation.run(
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
      switch (action) {
        case EventDetailBookingDockAction.none:
          return;
        case EventDetailBookingDockAction.book:
          unawaited(runBookAction(context));
          return;
        case EventDetailBookingDockAction.cancelBooking:
          final booking = participation;
          EventBookingController.cancelMutation.run(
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
          EventBookingController.leaveWaitlistMutation.run(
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
          EventBookingController.declineWaitlistOfferMutation.run(
            ref,
            (tx) => tx
                .get(eventBookingControllerProvider.notifier)
                .declineWaitlistOffer(event: event),
          );
          return;
      }
    }

    final leadingContent = switch (dockState.leadingKind) {
      EventDetailBookingDockLeadingKind.none => null,
      EventDetailBookingDockLeadingKind.price => EventPriceText(
        price: dockState.price ?? '',
        note: dockState.priceNote,
        warn: dockState.priceWarn,
      ),
      EventDetailBookingDockLeadingKind.booked => EventDockStatusText(
        icon: CatchIcons.success,
        label: context.l10n.eventsEventDetailCtaLabelYouReIn,
      ),
      EventDetailBookingDockLeadingKind.waitlistOffer => WaitlistOfferNotice(
        expiresAt: dockState.waitlistOfferExpiresAt,
        isDeclining: dockState.isSecondaryLoading,
        onDecline: dockState.isSecondaryActionEnabled
            ? () => runBookingDockAction(context, dockState.secondaryAction)
            : null,
      ),
      EventDetailBookingDockLeadingKind.attended => EventDockStatusText(
        icon: CatchIcons.activity,
        label: context.l10n.eventsEventDetailCtaLabelCompleted,
      ),
    };

    return EventBookingDock(
      buttonKey: _buttonKeyFor(dockState.buttonKey),
      label: dockState.label,
      onPressed: dockState.isPrimaryActionEnabled
          ? () => runBookingDockAction(context, dockState.primaryAction)
          : null,
      isLoading: dockState.isLoading,
      buttonAccentColor: dockState.useAccent ? bookingAccent : null,
      catchLine: dockState.catchLine,
      catchLineAccent: dockState.catchLine == null ? null : bookingAccent,
      leadingContent: leadingContent,
      errorMessage: errorMessage,
      footnote: dockState.membershipNote,
      upsell: switch (dockState.membershipOffer) {
        final offer? => HostMembershipUpsellBanner(
          offer: offer,
          onJoin: () => showHostMembershipPlanSheet(
            context,
            organizerId: viewer.organizerId,
            planId: offer.planId,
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

class EventPriceText extends StatelessWidget {
  const EventPriceText({
    super.key,
    required this.price,
    this.note,
    this.warn = false,
  });

  final String price;

  /// The line under the price: "a place" by default, or a scarcity note in
  /// the warning tone when [warn] is true.
  final String? note;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      gap: CatchStackGap.g2,
      children: [
        CatchText(price, variant: CatchTextVariant.titleRow, numeric: true),
        CatchText(
          note ?? context.l10n.eventPagePerPlace,
          variant: CatchTextVariant.bodyMeta,
          tone: warn ? CatchTextTone.warning : CatchTextTone.secondary,
          maxLines: 1,
        ),
      ],
    );
  }
}

class WaitlistOfferNotice extends StatelessWidget {
  const WaitlistOfferNotice({
    super.key,
    required this.expiresAt,
    required this.isDeclining,
    required this.onDecline,
  });

  final DateTime? expiresAt;
  final bool isDeclining;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final expiresLabel = expiresAt == null
        ? context.l10n.eventsEventDetailCtaVisiblecopyOfferActive
        : context.l10n.eventsEventDetailCtaVisiblecopyUntilTime(
            time: EventFormatters.time(expiresAt!),
          );
    return CatchStack(
      gap: CatchStackGap.g2,
      children: [
        CatchText(
          expiresLabel,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
          maxLines: 1,
        ),
        CatchButton.text(
          label: isDeclining
              ? context.l10n.eventsEventDetailCtaLabelDeclining
              : context.l10n.eventsEventDetailCtaLabelDecline,
          onPressed: onDecline,
          tone: CatchButtonTone.neutral,
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

class EventDockStatusText extends StatelessWidget {
  const EventDockStatusText({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      align: CatchStackAlign.center,
      children: [
        CatchIcon(icon, size: CatchIconSize.md),
        Flexible(
          child: CatchText(
            label,
            variant: CatchTextVariant.titleRow,
            maxLines: 2,
          ),
        ),
      ],
    );
  }
}
