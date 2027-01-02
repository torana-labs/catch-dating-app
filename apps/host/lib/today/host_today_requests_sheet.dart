import 'dart:math' as math;

import 'package:catch_bookings/data/host_requests_repository.dart';
import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the requests queue over Today, on the first person waiting at
/// [focus] when given.
Future<void> showHostTodayRequestsSheet(
  BuildContext context, {
  required String organizerId,
  HostTodayRequestFocus? focus,
}) => showCatchBottomSheet<void>(
  context: context,
  builder: (_) =>
      HostTodayRequestsSheet(organizerId: organizerId, focus: focus),
);

/// Everyone waiting across the organizer's coming events, as a queue: let
/// someone in, decline them or offer a waitlist spot, then the next person.
///
/// Reads the `hostEventRequestViews` listener behind
/// [hostOrganizerRequestsProvider] (block edges already removed). Writes go
/// through the per-event guest commands of [HostEventBookingController],
/// under the same keyed mutations the event guest list runs, so either
/// screen shows a decision in flight. The listener moves the queue on; no
/// read is restarted after a decision.
class HostTodayRequestsSheet extends ConsumerWidget {
  const HostTodayRequestsSheet({
    super.key,
    required this.organizerId,
    this.focus,
  });

  final String organizerId;
  final HostTodayRequestFocus? focus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final value = catchAsyncStateFromAsyncValue(
      ref.watch(hostOrganizerRequestsProvider(organizerId)),
    );
    final requests = value.value;
    if (requests == null) {
      final error = value.error;
      return CatchSheet.sections([
        if (error != null)
          CatchLocalizedErrorState(
            error,
            context: AppErrorContext.event,
            onRetry: () =>
                ref.invalidate(hostOrganizerRequestsProvider(organizerId)),
          )
        else
          CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var row = 0; row < 3; row++)
                  CatchPersonRow(
                    name: CatchSkeleton.samplePersonName,
                    support: l10n.hostRequestsNew,
                    onTap: () {},
                  ),
              ],
            ),
          ),
      ], title: l10n.hostRequestsTab);
    }
    final mutations = <String, Map<HostTodayDecision, Mutation<void>>>{
      for (final row in requests.rows) row.key: _mutationsOf(row),
    };
    final deciding = <String, HostTodayDecision>{};
    final failures = <String, Object>{};
    for (final MapEntry(key: key, value: list) in mutations.entries) {
      keepNewestMutationFailure(ref, [...list.values]);
      for (final MapEntry(key: decision, value: mutation) in list.entries) {
        final state = ref.watch(mutation);
        if (state.isPending) deciding[key] = decision;
        if (failedMutationError(state) case final error?) {
          failures[key] = error;
        }
      }
    }
    // Why [command] failed stands over the buttons of that person.
    void run(
      Mutation<void> mutation,
      Future<void> Function(HostEventBookingController) command,
    ) => mutation
        .run(
          ref,
          (tx) => command(tx.get(hostEventBookingControllerProvider.notifier)),
        )
        .ignore();
    return HostTodayRequestsBody(
      requests: requests,
      now: ref.watch(appClockProvider).now(),
      initialFocus: focus,
      deciding: deciding,
      failures: failures,
      onLetIn: (row) => run(
        _mutationsOf(row)[HostTodayDecision.letIn]!,
        (booking) =>
            booking.approveJoinRequest(eventId: row.eventId, userId: row.uid),
      ),
      onDecline: (row) => run(
        _mutationsOf(row)[HostTodayDecision.decline]!,
        (booking) =>
            booking.declineJoinRequest(eventId: row.eventId, userId: row.uid),
      ),
      onOffer: (row) => run(
        _mutationsOf(row)[HostTodayDecision.offer]!,
        (booking) => booking.createWaitlistOffers(
          eventId: row.eventId,
          userIds: [row.uid],
        ),
      ),
    );
  }

  /// Let in, Decline and Offer for [row], keyed as the event guest list keys
  /// them.
  static Map<HostTodayDecision, Mutation<void>> _mutationsOf(HostRequest row) =>
      {
        HostTodayDecision.letIn:
            HostEventBookingController.approveJoinRequestMutation(
              HostEventBookingController.approveJoinRequestMutationKey(
                eventId: row.eventId,
                userId: row.uid,
              ),
            ),
        HostTodayDecision.decline:
            HostEventBookingController.declineJoinRequestMutation(
              HostEventBookingController.declineJoinRequestMutationKey(
                eventId: row.eventId,
                userId: row.uid,
              ),
            ),
        HostTodayDecision.offer:
            HostEventBookingController.createWaitlistOfferMutation(
              HostEventBookingController.waitlistOfferMutationKey(
                eventId: row.eventId,
                userId: row.uid,
              ),
            ),
      };
}

/// What a host can decide about someone waiting.
enum HostTodayDecision { letIn, decline, offer }

enum _HostTodayRequestsFilter { all, asked, waitlist }

/// The queue itself, prop-driven so Widgetbook can show every state: the
/// filters and everyone waiting, or one person with the decision at the
/// foot. When a decision removes that person, the next one in the same
/// place takes over.
class HostTodayRequestsBody extends StatefulWidget {
  const HostTodayRequestsBody({
    super.key,
    required this.requests,
    required this.now,
    required this.onLetIn,
    required this.onDecline,
    required this.onOffer,
    this.initialFocus,
    this.deciding = const <String, HostTodayDecision>{},
    this.failures = const <String, Object>{},
  });

  final HostRequests requests;

  /// The clock that says whether a waitlist offer is still open.
  final DateTime now;

  /// Opens on the first person of this kind waiting at this event.
  final HostTodayRequestFocus? initialFocus;

  /// The decisions on their way, by the person's key.
  final Map<String, HostTodayDecision> deciding;

  /// Why the last decision about someone did not go through, by their key.
  final Map<String, Object> failures;
  final ValueChanged<HostRequest> onLetIn;
  final ValueChanged<HostRequest> onDecline;
  final ValueChanged<HostRequest> onOffer;

  @override
  State<HostTodayRequestsBody> createState() => _HostTodayRequestsBodyState();
}

class _HostTodayRequestsBodyState extends State<HostTodayRequestsBody> {
  _HostTodayRequestsFilter _filter = _HostTodayRequestsFilter.all;
  String? _selectedKey;
  int _selectedIndex = 0;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    final focus = widget.initialFocus;
    if (focus == null) return;
    _filter = focus.kind == HostRequestKind.request
        ? _HostTodayRequestsFilter.asked
        : _HostTodayRequestsFilter.waitlist;
    final rows = _rowsOf(_filter);
    final index = rows.indexWhere((row) => row.eventId == focus.eventId);
    if (index < 0) return;
    _selectedKey = rows[index].key;
    _selectedIndex = index;
    _open = true;
  }

  List<HostRequest> _rowsOf(_HostTodayRequestsFilter filter) {
    final all = widget.requests.rows;
    return switch (filter) {
      _HostTodayRequestsFilter.all => all,
      _HostTodayRequestsFilter.asked =>
        all.where((row) => row.kind == HostRequestKind.request).toList(),
      _HostTodayRequestsFilter.waitlist =>
        all.where((row) => row.kind == HostRequestKind.waitlist).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = _rowsOf(_filter);
    final kept = rows.indexWhere((row) => row.key == _selectedKey);
    final index = kept >= 0
        ? kept
        : math.min(_selectedIndex, math.max(0, rows.length - 1));
    final selected = rows.isEmpty ? null : rows[index];
    if (_open && selected != null) {
      final next = index + 1 < rows.length ? rows[index + 1] : null;
      return HostTodayRequestDetailBody(
        key: ValueKey<String>('host-request-detail-${selected.key}'),
        row: selected,
        now: widget.now,
        nextName: next == null ? null : hostTodayRequestName(l10n, next),
        deciding: widget.deciding[selected.key],
        error: widget.failures[selected.key],
        onBack: () => setState(() => _open = false),
        onLetIn: () => widget.onLetIn(selected),
        onDecline: () => widget.onDecline(selected),
        onOffer: () => widget.onOffer(selected),
      );
    }
    final all = widget.requests.rows;
    if (all.isEmpty) {
      return CatchSheet.sections([
        CatchEmptyState(
          icon: CatchIcons.people,
          title: l10n.hostRequestsEmptyTitle,
          message: l10n.hostRequestsEmptyBody,
        ),
      ], title: l10n.hostRequestsTab);
    }
    int count(HostRequestKind kind) =>
        all.where((row) => row.kind == kind).length;
    return CatchSheet.sections([
      CatchMetricPicker<_HostTodayRequestsFilter>(
        key: const ValueKey<String>('host-requests-filter'),
        label: l10n.hostRequestsTab,
        selected: _filter,
        options: [
          CatchOption(
            value: _HostTodayRequestsFilter.all,
            label: l10n.hostRequestsFilterAll,
            count: all.length,
          ),
          CatchOption(
            value: _HostTodayRequestsFilter.asked,
            label: l10n.hostRequestsFilterAsked,
            count: count(HostRequestKind.request),
          ),
          CatchOption(
            value: _HostTodayRequestsFilter.waitlist,
            label: l10n.hostRequestsFilterWaitlist,
            count: count(HostRequestKind.waitlist),
          ),
        ],
        onChanged: (filter) => setState(() {
          _filter = filter;
          _selectedKey = null;
          _selectedIndex = 0;
        }),
      ),
      CatchSection(
        title: switch (_filter) {
          _HostTodayRequestsFilter.all => l10n.hostRequestsFilterAll,
          _HostTodayRequestsFilter.asked => l10n.hostRequestsFilterAsked,
          _HostTodayRequestsFilter.waitlist => l10n.hostRequestsFilterWaitlist,
        },
        empty: l10n.hostRequestsEmptyTitle,
        children: [
          for (final (rowIndex, row) in rows.indexed)
            CatchPersonRow(
              key: ValueKey<String>('host-request-${row.key}'),
              name: hostTodayRequestName(l10n, row),
              support:
                  '${_subtitleOf(l10n, row, widget.now)}\n${row.eventName}',
              selected: row.key == selected?.key,
              onTap: () => setState(() {
                _selectedKey = row.key;
                _selectedIndex = rowIndex;
                _open = true;
              }),
            ),
        ],
      ),
      if (!widget.requests.complete)
        CatchNotice.inline(
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.info,
          body: l10n.hostRequestsPartial,
        ),
    ], title: l10n.hostRequestsTab);
  }
}

/// One waiting person: the facts for the decision, how they got here, and
/// the decision at the foot. A request is let in or declined; a waitlisted
/// person is offered a spot, once while an offer is open.
class HostTodayRequestDetailBody extends StatelessWidget {
  const HostTodayRequestDetailBody({
    super.key,
    required this.row,
    required this.now,
    required this.nextName,
    required this.deciding,
    required this.onBack,
    required this.onLetIn,
    required this.onDecline,
    required this.onOffer,
    this.error,
  });

  final HostRequest row;
  final DateTime now;

  /// Who the queue shows after this person; null for the last one.
  final String? nextName;

  /// The decision on its way; its button shows it.
  final HostTodayDecision? deciding;

  /// Why the last one did not go through.
  final Object? error;
  final VoidCallback onBack;
  final VoidCallback onLetIn;
  final VoidCallback onDecline;
  final VoidCallback onOffer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = hostTodayRequestName(l10n, row);
    final attended = row.attendedEventCount ?? 0;
    final askedAt = row.askedAt;
    final request = row.kind == HostRequestKind.request;
    final liveOffer = row.hasLiveOfferAt(now);
    final next = nextName;
    final offerExpiresAt = row.offerExpiresAt;
    return CatchSheet.sections(
      [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: CatchButton(
            key: const ValueKey<String>('host-request-back'),
            label: l10n.hostRequestsBack,
            leading: CatchIcon(CatchIcons.back),
            variant: CatchButtonVariant.quiet,
            onPressed: onBack,
          ),
        ),
        CatchSection(
          children: [
            CatchFactRow(
              label: l10n.hostRequestsFactEvent,
              value: row.eventName,
            ),
            CatchFactRow(
              label: l10n.hostRequestsFactWhen,
              value: AppTimeFormatters.monthDayTime(row.eventStart),
            ),
            CatchFactRow(
              label: l10n.hostRequestsFactPlaces,
              value: l10n.hostRequestsPlacesLeft(
                left: row.placesLeft,
                capacity: row.capacityLimit,
              ),
            ),
            CatchFactRow(
              label: l10n.hostRequestsFactWithYou,
              value: attended > 0
                  ? l10n.hostRequestsEvents(count: attended)
                  : l10n.hostRequestsNew,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostRequestsJourney,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchTimelineList(
              copy: CatchTimelineListCopy(
                done: l10n.hostRequestsStepDone,
                current: l10n.hostRequestsStepNow,
                next: l10n.hostRequestsStepNext,
              ),
              steps: [
                if (attended > 0)
                  CatchSectionStep(
                    title: l10n.hostRequestsCameBefore(
                      events: l10n.hostRequestsEvents(count: attended),
                    ),
                    status: CatchSectionStepStatus.done,
                  ),
                CatchSectionStep(
                  title: request
                      ? l10n.hostRequestsAskedStep(event: row.eventName)
                      : l10n.hostRequestsWaitlistStep(event: row.eventName),
                  meta: askedAt == null
                      ? null
                      : AppTimeFormatters.monthDay(askedAt),
                  status: CatchSectionStepStatus.current,
                  tone: CatchSectionStepTone.warning,
                ),
              ],
            ),
          ],
        ),
        // What the buttons below do next.
        if (!liveOffer)
          CatchText(
            next == null
                ? l10n.hostRequestsHears(name: name)
                : l10n.hostRequestsHearsThen(name: name, next: next),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
      title: name,
      primary: request
          ? CatchDockAction(
              label: l10n.hostRequestsLetIn,
              loading: deciding == HostTodayDecision.letIn,
              onPressed: onLetIn,
            )
          : CatchDockAction(
              label: liveOffer && offerExpiresAt != null
                  ? l10n.hostRequestsOffered(
                      date: AppTimeFormatters.monthDayTime(offerExpiresAt),
                    )
                  : l10n.hostRequestsOffer,
              loading: deciding == HostTodayDecision.offer,
              onPressed: liveOffer ? null : onOffer,
            ),
      secondary: request
          ? CatchDockAction(
              label: l10n.hostRequestsDecline,
              loading: deciding == HostTodayDecision.decline,
              onPressed: onDecline,
            )
          : null,
      error: switch (error) {
        null => null,
        final error => appErrorMessage(
          error,
          l10n: l10n,
          context: AppErrorContext.event,
        ),
      },
    );
  }
}

/// The person's public name, or a stand-in when they have none.
String hostTodayRequestName(AppLocalizations l10n, HostRequest row) =>
    row.name ?? l10n.hostRequestsGuest;

/// The line under a person: an open offer, else their waitlist place, else
/// their history with the organizer and when they asked.
String _subtitleOf(AppLocalizations l10n, HostRequest row, DateTime now) {
  final offerExpiresAt = row.offerExpiresAt;
  if (offerExpiresAt != null && row.hasLiveOfferAt(now)) {
    return l10n.hostRequestsOffered(
      date: AppTimeFormatters.monthDayTime(offerExpiresAt),
    );
  }
  final position = row.waitlistPosition;
  if (row.kind == HostRequestKind.waitlist && position != null) {
    return l10n.hostRequestsPosition(position: position);
  }
  final attended = row.attendedEventCount ?? 0;
  final history = attended > 0
      ? l10n.hostRequestsWithYou(
          events: l10n.hostRequestsEvents(count: attended),
        )
      : l10n.hostRequestsNew;
  final askedAt = row.askedAt;
  return askedAt == null
      ? history
      : l10n.hostRequestsAsked(
          history: history,
          date: AppTimeFormatters.monthDay(askedAt),
        );
}
