import 'dart:async';

import 'package:catch_bookings/domain/event_check_in_qr_payload.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/access/door_poster_sheet.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The venue check-in QR for a night that runs on the web runtime, with a
/// button that shares the runtime link and one that opens the join-only door
/// poster. It watches [eventVenueSessionProvider] (the `createEventVenueSession`
/// token the QR carries) and shares through the platform share sheet.
class HostEventCheckInQrSection extends ConsumerStatefulWidget {
  const HostEventCheckInQrSection({super.key, required this.event});

  final Event event;

  @override
  ConsumerState<HostEventCheckInQrSection> createState() =>
      _HostEventCheckInQrSectionState();
}

String hostEventVenueQrData({
  required Event event,
  required String venueSessionToken,
}) => EventVenueSessionQrPayload(
  eventId: event.id,
  venueSessionToken: venueSessionToken,
).encode(runtimeJoinUri: event.runtimeJoinUri());

class _HostEventCheckInQrSectionState
    extends ConsumerState<HostEventCheckInQrSection> {
  bool _sharing = false;

  /// Why the link could not be shared; it stays over the button.
  Object? _shareError;

  Future<void> _shareRuntimeLink(Uri runtimeLink) async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _shareError = null;
    });
    try {
      // provider-graph: ownership-widget-async:_HostEventCheckInQrSectionState._shareRuntimeLink:await:externalShareControllerProvider.shareText watch CAT156 -- Existing bounded review signal at _HostEventCheckInQrSectionState._shareRuntimeLink (await:externalShareControllerProvider.shareText). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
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
    final opens = widget.event.startTime.subtract(
      const Duration(
        minutes: BusinessRules.eventSelfCheckInWindowBeforeMinutes,
      ),
    );
    // There is no code to show before that; the link works already.
    final venueSessionAsync = DateTime.now().isBefore(opens)
        ? null
        : ref.watch(eventVenueSessionProvider(widget.event.id));
    return CatchStack(
      align: CatchStackAlign.start,
      children: [
        if (venueSessionAsync == null)
          CatchText(
            context.l10n.hostEventsCheckInQrOpens(
              when: AppTimeFormatters.dateTime(opens.toLocal()),
            ),
            tone: CatchTextTone.secondary,
          )
        else
          venueSessionAsync.when(
            data: (session) => CatchQrImage(
              key: ValueKey('host_event_live_qr_${session.expiresAtMillis}'),
              value: hostEventVenueQrData(
                event: widget.event,
                venueSessionToken: session.venueSessionToken,
              ),
              semanticLabel:
                  context.l10n.hostsHostEventAttendancePanelTitleCheckInQr,
            ),
            loading: () => SizedBox.square(
              dimension: CatchQrImageSize.lg.extent,
              child: const CatchLoadingIndicator(),
            ),
            error: (error, _) => CatchLocalizedErrorState(
              error,
              onRetry: () =>
                  ref.invalidate(eventVenueSessionProvider(widget.event.id)),
              mode: CatchErrorStateMode.inline,
            ),
          ),
        if (runtimeLink != null) ...[
          if (_shareError case final error?) CatchLocalizedErrorBanner(error),
          CatchButton(
            label: context.l10n.hostsHostEventAttendancePanelRuntimeShareLabel,
            leading: CatchIcon(CatchIcons.share),
            size: CatchButtonSize.md,
            variant: CatchButtonVariant.secondary,
            status: _sharing
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: () => _shareRuntimeLink(runtimeLink),
          ),
          CatchButton(
            key: const ValueKey('host_event_door_poster'),
            label: context.l10n.hostsDoorPosterAction,
            leading: CatchIcon(CatchIcons.qrCode),
            size: CatchButtonSize.md,
            variant: CatchButtonVariant.secondary,
            onPressed: () => unawaited(
              showHostDoorPoster(
                context,
                eventName: widget.event.name,
                joinLink: runtimeLink,
                share: ref.read(externalShareControllerProvider),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
