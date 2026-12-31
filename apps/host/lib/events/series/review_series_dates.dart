import 'dart:async';

import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_host_app/events/series/series_dates_controller.dart';
import 'package:catch_host_app/events/series/widgets/series_dates_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the drafts of a weekly event and publishes the ones the host keeps
/// on. [dates] is settled when it opens, so a date stays listed with its
/// result once it is no longer a draft.
Future<void> reviewHostSeriesDates(
  BuildContext context, {
  required String organizerId,
  required String seriesId,
  required List<PrivateEventSetupInventoryItem> dates,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final controller = hostSeriesDatesControllerProvider(
    organizerId: organizerId,
    seriesId: seriesId,
  );
  await showCatchBottomSheet<void>(
    context: context,
    builder: (sheetContext) => Consumer(
      builder: (context, ref, _) => HostSeriesDatesSheet(
        dates: dates,
        state: ref.watch(controller),
        onPublish: (eventIds) =>
            unawaited(ref.read(controller.notifier).publish(eventIds)),
        onDone: () => Navigator.of(sheetContext).pop(),
      ),
    ),
  );
  container.read(controller.notifier).clear();
}
