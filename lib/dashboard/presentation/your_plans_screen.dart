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

/// Your plans, opened from Home: what the guest booked and saved over the
/// next two weeks, and their nights out so far.
///
/// Home pushes it in place until the consumer router owns a route for it.
/// It resolves who is signed in, watches [yourPlansStateProvider], keeps
/// the picked day and turns the body's callbacks into navigation.
class YourPlansScreen extends ConsumerStatefulWidget {
  const YourPlansScreen({super.key, required this.now});

  /// The moment the plans are read as of: Home's clock when it opened them.
  final DateTime now;

  /// Pushes Your plans over Home.
  static Future<void> open(BuildContext context, {required DateTime now}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => YourPlansScreen(now: now)),
      );

  @override
  ConsumerState<YourPlansScreen> createState() => _YourPlansScreenState();
}

class _YourPlansScreenState extends ConsumerState<YourPlansScreen> {
  DateTime? _selectedDay;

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
      body = YourPlansBody(
        state: const YourPlansState.loading(),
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
              organizerNames: organizerNames ?? const <String, String>{},
              onSelectDay: (day) => setState(
                () => _selectedDay = _selectedDay == day ? null : day,
              ),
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
        ),
        body: body,
      ),
    );
  }

  void _openEvent(GuestEventCard event) {
    context.pushNamed(
      Routes.dashboardEventDetailScreen.name,
      pathParameters: {
        'organizerId': event.organizerId,
        'eventId': event.eventId,
      },
    );
  }
}
