import 'dart:async';

import 'package:catch_bookings/domain/event_check_in_qr_payload.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_venue_session.dart';
import 'package:catch_host_app/events/access/door_poster_sheet.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The check-in QR of an event booked on another site, in a sheet to hold up at
/// the door, with the guest link to share and the join-only door poster. It
/// watches [eventVenueSessionProvider] (the `createEventVenueSession` token the
/// QR carries) and shares through the platform share sheet.
class HostEventCheckInQrSheet extends ConsumerStatefulWidget {
  const HostEventCheckInQrSheet({super.key, required this.event});

  final Event event;

  @override
  ConsumerState<HostEventCheckInQrSheet> createState() =>
      _HostEventCheckInQrSheetState();
}

String hostEventVenueQrData({
  required Event event,
  required String venueSessionToken,
}) => EventVenueSessionQrPayload(
  eventId: event.id,
  venueSessionToken: venueSessionToken,
).encode(runtimeJoinUri: event.runtimeJoinUri());

class _HostEventCheckInQrSheetState
    extends ConsumerState<HostEventCheckInQrSheet> {
  bool _sharing = false;

  /// When the server starts giving the code out. Until then there is none to
  /// show, while the link works already.
  late final DateTime _opensAt = widget.event.startTime.subtract(
    const Duration(minutes: BusinessRules.eventSelfCheckInWindowBeforeMinutes),
  );
  Timer? _opening;

  @override
  void initState() {
    super.initState();
    // A sheet held open until then shows the code by itself. It looks at the
    // clock now and then, because one long wait stops while a phone sleeps.
    if (!_open) {
      _opening = Timer.periodic(EventVenueSession.openingCheck, (timer) {
        if (!_open) return;
        timer.cancel();
        setState(() {});
      });
    }
  }

  bool get _open => !ref.read(appClockProvider).now().isBefore(_opensAt);

  @override
  void dispose() {
    _opening?.cancel();
    super.dispose();
  }

  /// Why the link could not be shared; it stays over the button.
  Object? _shareError;

  Future<void> _shareRuntimeLink(Uri runtimeLink) async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _shareError = null;
    });
    try {
      // provider-graph: ownership-widget-async:_HostEventCheckInQrSheetState._shareRuntimeLink:await:externalShareControllerProvider.shareText watch CAT156 -- Existing bounded review signal at _HostEventCheckInQrSheetState._shareRuntimeLink (await:externalShareControllerProvider.shareText). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await ref
          .read(externalShareControllerProvider)
          .shareText(
            subject:
                context.l10n.hostsHostEventAttendancePanelRuntimeShareSubject,
            text: context.l10n.hostsHostEventAttendancePanelRuntimeShareText(
              runtimeUrl: runtimeLink.toString(),
            ),
          );
      if (mounted) {
        showCatchNotice(
          context,
          context.l10n.hostsHostEventAttendancePanelRuntimeShareReady,
        );
      }
    } catch (error) {
      if (mounted) setState(() => _shareError = error);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final runtimeLink = widget.event.runtimeJoinUri();
    final venueSessionAsync = _open
        ? ref.watch(eventVenueSessionProvider(widget.event.id))
        : null;
    final l10n = context.l10n;
    final error = _shareError;
    return CatchSheet.sections(
      [
        CatchStack(
          align: CatchStackAlign.center,
          children: [
            if (venueSessionAsync == null)
              CatchText(
                l10n.hostEventsCheckInQrOpens(
                  when: AppTimeFormatters.dateTime(_opensAt.toLocal()),
                ),
                align: TextAlign.center,
                tone: CatchTextTone.secondary,
              )
            else
              venueSessionAsync.when(
                data: (session) => CatchQrImage(
                  key: ValueKey(
                    'host_event_live_qr_${session.expiresAtMillis}',
                  ),
                  value: hostEventVenueQrData(
                    event: widget.event,
                    venueSessionToken: session.venueSessionToken,
                  ),
                  semanticLabel:
                      l10n.hostsHostEventAttendancePanelTitleCheckInQr,
                ),
                loading: () => CatchSkeleton.content(
                  child: CatchQrImage(
                    value: CatchSkeleton.sampleRecordTitle,
                    semanticLabel:
                        l10n.hostsHostEventAttendancePanelTitleCheckInQr,
                  ),
                ),
                error: (error, _) => CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                  onRetry: () => ref.invalidate(
                    eventVenueSessionProvider(widget.event.id),
                  ),
                ),
              ),
          ],
        ),
      ],
      title: l10n.hostsHostEventAttendancePanelTitleCheckInQr,
      subtitle: l10n.hostsHostEventAttendancePanelBodyCheckInQr,
      error: error == null ? null : appErrorMessage(error, l10n: l10n),
      primary: runtimeLink == null
          ? null
          : CatchDockAction(
              label: l10n.hostsHostEventAttendancePanelRuntimeShareLabel,
              loading: _sharing,
              onPressed: () => _shareRuntimeLink(runtimeLink),
            ),
      secondary: runtimeLink == null
          ? null
          : CatchDockAction(
              key: const ValueKey('host_event_door_poster'),
              label: l10n.hostsDoorPosterAction,
              onPressed: () => unawaited(
                showHostDoorPoster(
                  context,
                  eventName: widget.event.name,
                  joinLink: runtimeLink,
                  share: ref.read(externalShareControllerProvider),
                ),
              ),
            ),
    );
  }
}
