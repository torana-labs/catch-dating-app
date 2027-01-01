import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_insights/data/host_attention_repository.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:intl/intl.dart';

/// What one person has to do for one organizer that isn't about a single
/// event: its money, its connections, their agents, and the optional setup.
///
/// Today lists them with the events' work, and the page each one lives on
/// marks itself from this same list, so the two can't disagree. How much each
/// asks for is its kind's level in the catalog.
@immutable
class HostTodos {
  const HostTodos({
    this.items = const <HostAttentionItem>[],
    this.checking = false,
  });

  final List<HostAttentionItem> items;

  /// Something has not answered yet, so an empty list is not an all-clear.
  final bool checking;

  List<HostAttentionItem> of(HostAttentionLevel level) =>
      List<HostAttentionItem>.unmodifiable([
        for (final item in items)
          if (item.kind.level == level) item,
      ]);

  /// What marks the page at [route]; null when nothing does. Optional work
  /// marks nothing.
  HostAttentionItem? on(HostAttentionDestinationRoute route) => items
      .where(
        (item) =>
            item.destination.route == route &&
            item.kind.level != HostAttentionLevel.whenYouHaveTime,
      )
      .firstOrNull;

  bool has(HostAttentionKind kind) => items.any((item) => item.kind == kind);
}

/// Collects what [request]'s person has to do, each thing only for someone
/// who may open the page it lives on.
///
/// It is for a screen's build, with the screen's own `ref.watch`. Several of
/// these reads ask the server again on every return, and a provider that
/// rebuilt on their answers would return to them at once, without end.
///
/// A read that failed stays quiet here, because the page itself says so:
/// offline at the door it would always fail, while Today's listeners still
/// answer.
HostTodos watchHostTodos(
  T Function<T>(ProviderListenable<T> provider) watch,
  OrganizerTabRequest request, {
  required DateTime now,
  required String locale,
}) {
  final id = request.organizer.id;
  final member = watch(organizerMemberProvider(request));
  var checking = member.pending;
  T? read<T>(ProviderListenable<AsyncValue<T>> provider) {
    final value = catchAsyncStateFromAsyncValue(watch(provider));
    if (!value.hasData && !value.hasError) checking = true;
    return value.value;
  }

  final items = <HostAttentionItem>[];
  if (member.isOwner) {
    final refunds = read(
      organizerRefundsControllerProvider(
        id,
      ).select((read) => read.whenData((state) => state.refunds)),
    );
    if (refunds != null && refunds.isNotEmpty) {
      items.add(_refunds(id, refunds, now: now, locale: locale));
    }
    items.addAll(
      _bill(read(hostOrganizerBillsProvider(id)), now: now, locale: locale),
    );
  }
  final session = catchAsyncStateFromAsyncValue(
    watch(authenticatedSessionProvider),
  ).value;
  final asked = session == null ? null : read(agentApprovalsProvider(session));
  if (asked != null && asked.isNotEmpty) {
    items.add(_approvals(request.uid, asked));
  }

  if (member.has(OrganizerPermission.money)) {
    // The server asks for the account a paid event needs soon. One setup is
    // one thing to do, so what the phone knows gives way to it.
    final needed = watch(hostAttentionProjectionProvider(id)).value?.items
        .where((item) => item.kind == HostAttentionKind.payoutSetup)
        .firstOrNull;
    final payments = watch(organizerPaymentsProvider(request));
    if (needed != null) {
      items.add(needed);
    } else if (payments != null) {
      items.addAll(
        _connection(
          payments.connection,
          id: id,
          now: now,
          broken: HostAttentionKind.paymentConnectionBroken,
          unfinished: HostAttentionKind.paymentConnectionUnfinished,
          context: HostAttentionContext(provider: payments.provider),
        ),
      );
    }
  }
  if (member.has(OrganizerPermission.messages)) {
    items.addAll(
      _connection(
        organizerWhatsappConnection(read(hostMessagingSetupProvider(id))),
        id: id,
        now: now,
        broken: HostAttentionKind.whatsappConnectionBroken,
        unfinished: HostAttentionKind.whatsappConnectionUnfinished,
      ),
    );
  }
  if (member.isOwner) {
    final standing = read(organizerWebAddressStandingProvider(id));
    items.addAll(
      _connection(
        organizerWebAddressConnection(standing),
        id: id,
        now: now,
        broken: HostAttentionKind.webAddressBroken,
        unfinished: HostAttentionKind.webAddressUnfinished,
        context: HostAttentionContext(
          subjectLabel: standing?.address?.hostname,
        ),
      ),
    );
  }
  items.addAll(watch(hostTodaySetupProvider(request)));
  return HostTodos(items: List.unmodifiable(items), checking: checking);
}

/// The refunds the owner makes by hand, oldest due first. A guest waits for
/// their money, so they block.
HostAttentionItem _refunds(
  String organizerId,
  List<OrganizerRefund> refunds, {
  required DateTime now,
  required String locale,
}) {
  final amounts = <String, int>{};
  for (final refund in refunds) {
    amounts.update(
      refund.currency,
      (total) => total + refund.amountMinor,
      ifAbsent: () => refund.amountMinor,
    );
  }
  return HostAttentionItem.onPhone(
    HostAttentionKind.refundByHand,
    sourceId: organizerId,
    dueAt: refunds.first.dueSince,
    urgency: HostAttentionUrgency.immediate,
    blocking: true,
    context: HostAttentionContext(
      subjectLabel: [
        for (final MapEntry(key: currency, value: minor) in amounts.entries)
          hostSalesMoney(locale, currency, minor),
      ].join(' + '),
      count: refunds.length,
      days: refunds.first.daysDueAt(now),
    ),
  );
}

/// What the person's own agents ask them to approve, in the server's words.
/// A request runs out after a day, so they are due now.
HostAttentionItem _approvals(String uid, List<AgentApproval> asked) =>
    HostAttentionItem.onPhone(
      HostAttentionKind.agentApproval,
      sourceId: uid,
      assignedHostUid: uid,
      dueAt: asked
          .map((approval) => approval.approveBy)
          .reduce((a, b) => a.isBefore(b) ? a : b),
      urgency: HostAttentionUrgency.immediate,
      context: HostAttentionContext(
        subjectLabel: asked.first.headline,
        count: asked.length,
      ),
    );

/// The unpaid bill due first.
Iterable<HostAttentionItem> _bill(
  List<HostOrganizerBill>? bills, {
  required DateTime now,
  required String locale,
}) sync* {
  final open = [
    for (final bill in bills ?? const <HostOrganizerBill>[])
      if (bill.status == HostOrganizerBillStatus.sent && bill.dueAt != null)
        bill,
  ]..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
  final bill = open.firstOrNull;
  if (bill == null) return;
  yield HostAttentionItem.onPhone(
    HostAttentionKind.billPayment,
    sourceId: bill.billId,
    dueAt: bill.dueAt!,
    urgency: bill.isOverdueAt(now)
        ? HostAttentionUrgency.immediate
        : bill.dueAt!.difference(now).inHours < hostAttentionSoonHours
        ? HostAttentionUrgency.soon
        : HostAttentionUrgency.upcoming,
    context: HostAttentionContext(
      subjectLabel: DateFormat.MMMM(locale).format(bill.month),
    ),
  );
}

/// What a connection asks for: to be fixed, to be finished, or nothing.
Iterable<HostAttentionItem> _connection(
  OrganizerConnection? connection, {
  required String id,
  required DateTime now,
  required HostAttentionKind broken,
  required HostAttentionKind unfinished,
  HostAttentionContext context = const HostAttentionContext(),
}) => switch (connection) {
  OrganizerConnection.broken => [
    HostAttentionItem.onPhone(
      broken,
      sourceId: id,
      dueAt: now,
      urgency: HostAttentionUrgency.immediate,
      context: context,
    ),
  ],
  OrganizerConnection.unfinished => [
    HostAttentionItem.onPhone(
      unfinished,
      sourceId: id,
      dueAt: now,
      context: context,
    ),
  ],
  _ => const [],
};
