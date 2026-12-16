import 'package:catch_consumer_app/profile/activity/you_activity_body.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:catch_dating_app/contexts/insights/data/user_analytics_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Your activity, pushed from the You tab: the guest's events, profile views
/// and chats over a range, read from getUserAnalytics.
class YouActivityScreen extends ConsumerStatefulWidget {
  const YouActivityScreen({super.key});

  @override
  ConsumerState<YouActivityScreen> createState() => _YouActivityScreenState();
}

class _YouActivityScreenState extends ConsumerState<YouActivityScreen> {
  var _range = UserAnalyticsRangePreset.thirtyDays;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = UserAnalyticsQuery(
      rangePreset: _range,
      granularity: youActivityGranularity(_range),
    );
    final report = catchAsyncStateFromAsyncValue(
      ref.watch(userAnalyticsProvider(query)),
    );
    final state = YouActivityState.of(
      range: _range,
      report: report.hasData ? report.value : null,
      error: report.hasError ? report.error : null,
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('you-activity-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.youActivityTitle,
          back: CatchTopBarBack(label: l10n.youBack),
        ),
        body: YouActivityBody(
          state: state,
          onRange: (range) => setState(() => _range = range),
          onRetry: () => ref.invalidate(userAnalyticsProvider(query)),
        ),
      ),
    );
  }
}
