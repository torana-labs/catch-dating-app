import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/your_plans_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The calendar route: Your plans, the same screen Home opens, with plans
/// opening their event page under the calendar route.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({
    super.key,
    this.referenceNow,
    this.initialSelectedDate,
    this.initialExpanded = false,
  });

  /// The moment the plans are read as of; now by default.
  final DateTime? referenceNow;

  /// The day picked when the route opens; null shows every plan.
  final DateTime? initialSelectedDate;

  /// Whether the route opens on the whole month.
  final bool initialExpanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) => YourPlansScreen(
    now: referenceNow ?? ref.watch(dashboardNowProvider),
    initialDay: initialSelectedDate,
    initialMonthView: initialExpanded,
  );
}
