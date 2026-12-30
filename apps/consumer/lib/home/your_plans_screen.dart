import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_consumer_app/home/near_you_events.dart';
import 'package:catch_consumer_app/home/widgets/near_you_section.dart';
import 'package:catch_consumer_app/home/your_plans_body.dart';
import 'package:catch_consumer_app/home/your_plans_controller.dart';
import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Your plans: what the guest booked and saved over the next two weeks or
/// the month, the bookings gone by, and their nights out so far.
///
/// The calendar route shows it through CalendarScreen, opened from Home's
/// Plans and the You tab alike; a tapped plan opens its event page under that
/// route. It resolves who is signed in, watches
/// [yourPlansStateProvider], keeps the picked day and the two weeks / month
/// switch, and turns the body's callbacks into navigation.
class YourPlansScreen extends ConsumerStatefulWidget {
  const YourPlansScreen({
    super.key,
    required this.now,
    this.initialDay,
    this.initialMonthView = false,
  });

  /// The moment the plans are read as of: Home's clock when it opened them.
  final DateTime now;

  /// The day picked when the screen opens; null shows every plan.
  final DateTime? initialDay;

  /// Whether the screen opens on the whole month.
  final bool initialMonthView;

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
        title: l10n.loadFailedYourPlans,
        context: AppErrorContext.auth,
        onRetry: () => ref.invalidate(uidProvider),
      );
    } else if (uid == null) {
      // Signed out, the router is already on its way to sign-in.
      body = const CatchPageBody(child: YourPlansSkeleton());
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
              title: l10n.loadFailedYourPlans,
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
              onExplore: _openExplore,
              onRetryNightsOut: () =>
                  ref.invalidate(watchAttendedEventCardsProvider(uid)),
              nearby: [
                if (state.isEmpty)
                  if (ref.watch(nearYouEventsProvider()) case (
                    :final city,
                    :final events,
                  ) when events.data?.isNotEmpty ?? true)
                    NearYouSection(
                      events: events,
                      city: city,
                      onOpenEvent: (event) => context.pushNamed(
                        Routes.calendarEventDetailScreen.name,
                        pathParameters: event.detailRouteParameters,
                        extra: event,
                      ),
                      onRetry: () => ref.invalidate(discoverableEventsProvider),
                    ),
              ],
            );
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('your-plans-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.dashboardHomeYourPlans,
          back: const CatchTopBarBack(),
          action: CatchTopBarAction(
            label: l10n.dashboardPlansToday,
            onPressed: () => setState(() {
              _selectedDay = DateUtils.dateOnly(widget.now);
              _month = null;
            }),
          ),
        ),
        body: body,
      ),
    );
  }

  void _openExplore() => context.go(Routes.exploreScreen.path);

  void _openEvent(GuestEventCard event) {
    context.pushNamed(
      Routes.calendarEventDetailScreen.name,
      pathParameters: {
        'organizerId': event.organizerId,
        'eventId': event.eventId,
      },
    );
  }
}
