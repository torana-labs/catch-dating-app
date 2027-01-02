import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Asking a guest to pay for their offer, sent by the platform: the exact
/// words first, then the button, then where it went. An offer is asked for
/// once in each place, so the button goes once it is sent.
class HostOfferRequestSection extends StatelessWidget {
  const HostOfferRequestSection({
    super.key,
    required this.name,
    required this.view,
    required this.busy,
    required this.onSend,
  });

  final String name;
  final HostOfferRequestView view;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final request = view.request;
    final ready = request.lanesWith(HostPaymentRequestStatus.ready);
    final sent = request.sentTo;
    final message = request.message;
    final title = l10n.hostFormsOfferRequestTitle(name: name);
    final note = sent.isNotEmpty
        ? l10n.hostFormsOfferRequestSent(ways: _ways(l10n, sent))
        : ready.isNotEmpty
        ? l10n.hostFormsOfferRequestReady(ways: _ways(l10n, ready))
        : l10n.hostFormsOfferRequestUnreachable(name: name);
    final send = ready.isEmpty
        ? null
        : CatchButton(
            key: const ValueKey<String>('host-offer-send-request'),
            label: l10n.hostFormsOfferRequestSend,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            status: view.sending
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: busy || view.sending ? null : onSend,
          );
    final error = view.failed ? l10n.hostFormsOfferRequestFailed : null;
    return CatchStack(
      key: const ValueKey<String>('host-offer-payment-request'),
      gap: CatchStackGap.g6,
      children: [
        if (message != null && send != null)
          CatchMessagePreview(
            title: title,
            note: note,
            text: message,
            error: error,
            actions: [send],
          )
        else ...[
          CatchText(title, variant: CatchTextVariant.titleRow),
          CatchText(
            note,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
          if (error != null)
            CatchNotice.inline(body: error, tone: CatchNoticeTone.danger),
          ?send,
        ],
      ],
    );
  }

  static String _ways(
    AppLocalizations l10n,
    List<HostPaymentRequestLane> lanes,
  ) => switch (lanes) {
    [_, _, ...] => l10n.hostFormsOfferRequestByBoth,
    [HostPaymentRequestLane.email] => l10n.hostFormsOfferRequestByEmail,
    _ => l10n.hostFormsOfferRequestByWhatsapp,
  };
}
