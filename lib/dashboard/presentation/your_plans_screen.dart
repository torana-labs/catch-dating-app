import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/data/guest_event_cards_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizer_name_lookup.dart';
import 'package:catch_dating_app/dashboard/presentation/your_plans_body.dart';
import 'package:catch_dating_app/dashboard/presentation/your_plans_controller.dart';
import 'package:catch_dating_app/dashboard/presentation/your_plans_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Your plans: what the guest booked and saved over the next two weeks or
/// the month, the bookings gone by, and their nights out so far.
///
/// Home pushes it in place, and the calendar route shows it through
/// CalendarScreen. It resolves who is signed in, watches
/// [yourPlansStateProvider], keeps the picked day and the two weeks / month
/// switch, and turns the body's callbacks into navigation.
class YourPlansScreen extends ConsumerStatefulWidget {
  const YourPlansScreen({
    super.key,
    required this.now,
    this.initialDay,
    this.initialMonthView = false,
    this.eventRoute = Routes.dashboardEventDetailScreen,
  });

  /// The moment the plans are read as of: Home's clock when it opened them.
  final DateTime now;

  /// The day picked when the screen opens; null shows every plan.
  final DateTime? initialDay;

  /// Whether the screen opens on the whole month.
  final bool initialMonthView;

  /// The route a tapped plan opens, so each entry point keeps its own
  /// back stack.
  final Routes eventRoute;

  /// Pushes Your plans over Home.
  static Future<void> open(BuildContext context, {required DateTime now}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => YourPlansScreen(now: now)),
      );

  @override
  ConsumerState<YourPlansScreen> createState() => _YourPlansScreenState();
}

class _YourPlansScreenState extends ConsumerState<YourPlansScreen> {
  late DateTime? _selectedDay = widget.initialDay == null
      ? null
      : DateUtils.dateOnly(widget.initialDay!);
  late bool _monthView = widget.initialMonthView;
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = uidState.value;

    final Widget body;
    if (uidState.hasError) {
      body = CatchLocalizedErrorState(
        uidState.error!,
        context: AppErrorContext.auth,
        onRetry: () => ref.invalidate(uidProvider),
      );
    } else if (uid == null) {
      // Signed out there is nothing to read: the auth read is still going,
      // or the plans are empty.
      body = YourPlansBody(
        state: uidState.isLoading
            ? const YourPlansState.loading()
            : buildYourPlansState(
                signedUp: const <GuestEventCard>[],
                savedCards: const <GuestEventCard>[],
                attended: null,
                now: widget.now,
              ),
        onSelectDay: (_) {},
        onOpenEvent: (_) {},
        onAllSaved: () {},
      );
    } else {
      final state = ref.watch(
        yourPlansStateProvider(uid: uid, now: widget.now),
      );
      final organizerIds = state.organizerIds;
      final organizerNames = organizerIds.isEmpty
          ? null
          : catchAsyncStateFromAsyncValue(
              ref.watch(
                organizerNameLookupProvider(
                  OrganizerNameLookupQuery(organizerIds),
                ),
              ),
            ).value;
      body = state.status == YourPlansStatus.error
          ? CatchLocalizedErrorState(
              state.error!,
              context: AppErrorContext.event,
              onRetry: () {
                ref.invalidate(watchSignedUpEventCardsProvider(uid));
                ref.invalidate(watchSavedEventCardsProvider(uid));
              },
            )
          : YourPlansBody(
              state: state,
              selectedDay: _selectedDay,
              monthView: _monthView,
              onMonthViewChanged: (month) => setState(() => _monthView = month),
              month: _month,
              onMonthChanged: (month) => setState(() => _month = month),
              organizerNames: organizerNames ?? const <String, String>{},
              onSelectDay: (day) => setState(() {
                _selectedDay = _selectedDay == day ? null : day;
                _month = null;
              }),
              onOpenEvent: _openEvent,
              onAllSaved: () =>
                  context.pushNamed(Routes.savedEventsScreen.name),
            );
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('your-plans-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.dashboardHomeYourPlans,
          back: const CatchTopBarBack(),
          actions: [
            CatchButton(
              key: const ValueKey<String>('your-plans-today'),
              label: l10n.dashboardPlansToday,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              onPressed: () => setState(() {
                _selectedDay = DateUtils.dateOnly(widget.now);
                _month = null;
              }),
            ),
          ],
        ),
        body: body,
      ),
    );
  }

  void _openEvent(GuestEventCard event) {
    context.pushNamed(
      widget.eventRoute.name,
      pathParameters: {
        'organizerId': event.organizerId,
        'eventId': event.eventId,
      },
    );
  }
}
