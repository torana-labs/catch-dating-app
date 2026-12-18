import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';

extension EventDomainReadiness on Event {
  bool get requiresRunPreferences {
    return switch (activityKind) {
      ActivityKind.socialRun || ActivityKind.running => true,
      _ => false,
    };
  }
}
