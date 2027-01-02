import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// What Sales reports first: the month, the steps to the months around it, and
/// what reached the organizer's account in it.
class HostSalesTitleCard extends StatelessWidget {
  const HostSalesTitleCard({
    super.key,
    required this.state,
    required this.onAction,
  });

  final HostSalesState state;
  final ValueChanged<HostSalesAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final summary = state.summary;
    final net = hostSalesMoney(
      locale,
      state.currencyCode,
      summary?.netMinor ?? 0,
    );
    // A market with one provider names it: every sale there runs through it.
    final provider = switch (providersForCurrency(state.currencyCode)) {
      [final only] => only.label,
      _ => null,
    };
    return CatchTitleCard(
      body: CatchStack(
        direction: CatchStackDirection.row,
        justify: CatchStackJustify.between,
        align: CatchStackAlign.center,
        children: [
          Flexible(
            child: Semantics(
              label: l10n.hostSalesMonthLabel,
              child: CatchText(
                DateFormat.yMMMM(locale).format(state.month.firstDay),
                key: const ValueKey<String>('host-sales-month'),
                variant: CatchTextVariant.titleRow,
              ),
            ),
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            children: [
              CatchIconAction(
                key: const ValueKey<String>('host-sales-previous'),
                tooltip: l10n.hostSalesPreviousMonth,
                size: GeneratedCatchSizeTokens.controlMd,
                onPressed: () => onAction(HostSalesAction.previousMonth),
                child: CatchIcon(CatchIcons.previous),
              ),
              CatchIconAction(
                key: const ValueKey<String>('host-sales-next'),
                tooltip: l10n.hostSalesNextMonth,
                size: GeneratedCatchSizeTokens.controlMd,
                status: state.canGoNext
                    ? CatchIconActionStatus.enabled
                    : CatchIconActionStatus.disabled,
                onPressed: state.canGoNext
                    ? () => onAction(HostSalesAction.nextMonth)
                    : null,
                child: CatchIcon(CatchIcons.next),
              ),
            ],
          ),
        ],
      ),
      // A net that failed to load is left out: the notice under the card says
      // why, and a placeholder would look like it is still on its way.
      figure: summary == null && state.error != null
          ? null
          : CatchTitleCardFigure(
              key: const ValueKey<String>('host-sales-net'),
              value: net,
              label: switch ((provider, state.isCurrentMonth)) {
                (final name?, true) => l10n.hostSalesNetToSoFar(provider: name),
                (final name?, false) => l10n.hostSalesNetTo(provider: name),
                (null, true) => l10n.hostSalesNetKickerSoFar,
                (null, false) => l10n.hostSalesNetKicker,
              },
              loading: summary == null,
            ),
    );
  }
}

/// The month's net with its month, which the small bar keeps once the card has
/// scrolled away; null while it is read.
String? hostSalesStatusText(BuildContext context, HostSalesState state) {
  final summary = state.summary;
  if (summary == null) return null;
  final locale = Localizations.localeOf(context).toLanguageTag();
  return context.l10n.hostSalesNetInMonth(
    amount: hostSalesMoney(locale, state.currencyCode, summary.netMinor),
    month: DateFormat.MMMM(locale).format(state.month.firstDay),
  );
}
