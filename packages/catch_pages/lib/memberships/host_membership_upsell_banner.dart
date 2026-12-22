import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_payments/domain/host_membership_event_facts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Checkout upsell when a membership would make this event cheaper, free or
/// bookable at all.
class HostMembershipUpsellBanner extends StatelessWidget {
  const HostMembershipUpsellBanner({
    super.key,
    required this.offer,
    required this.currency,
    required this.onJoin,
  });

  final HostMembershipEventOffer offer;

  /// The event's currency: an offer prices its plan in the currency of the
  /// event it is shown on, since member prices apply only there.
  final String currency;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final planPrice = hostMembershipIntervalPrice(
      l10n,
      offer.planPriceInPaise,
      offer.interval,
      currency: currency,
    );
    return CatchBanner(
      key: const ValueKey('host-membership-upsell'),
      icon: CatchIcons.membership,
      title: offer.unlocksAccess
          ? l10n.membershipsUpsellUnlockTitle
          : offer.makesEventFree
          ? l10n.membershipsUpsellFreeTitle
          : l10n.membershipsUpsellSaveTitle(
              price: hostMembershipPrice(
                offer.memberPriceInPaise,
                currency: currency,
              ),
            ),
      message: l10n.membershipsUpsellMessage(
        planName: offer.planName,
        planPrice: planPrice,
      ),
      actions: [
        CatchButton(
          label: l10n.membershipsUpsellAction,
          size: CatchButtonSize.md,
          onPressed: onJoin,
        ),
      ],
    );
  }
}
