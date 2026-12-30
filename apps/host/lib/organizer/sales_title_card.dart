import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// What Sales reports first: the month, the steps to the months around it, and
/// what reached the organizer's account in it. The small bar keeps the amount
/// and its month. Before anything was ever sold there is nothing to report, so
/// the page has no card.
CatchTitleCard? hostSalesTitleCard(
  BuildContext context, {
  required HostSalesState state,
  required ValueChanged<HostSalesAction> onAction,
}) {
  if (state.nothingYet) return null;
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
    key: const ValueKey<String>('host-sales-title-card'),
    selector: CatchStack(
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
              child: CatchIcon(CatchIcons.back),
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
              child: CatchIcon(CatchIcons.forward),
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
    summary: summary == null
        ? null
        : l10n.hostSalesNetInMonth(
            amount: net,
            month: DateFormat.MMMM(locale).format(state.month.firstDay),
          ),
  );
}
