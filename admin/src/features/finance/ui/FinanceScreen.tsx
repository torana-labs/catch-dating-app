import {brand} from "@catch/brand";
import {
  CatchBarIndicator,
  CatchButton,
  CatchDialog,
  CatchEmptyState,
  CatchField,
  CatchStack,
  CatchIndexRow,
  CatchMetricSection,
  CatchPaneLayout,
  CatchSection,
  CatchText,
  CatchWorkspaceHeader,
  type CatchMetricData,
} from "@catch/web-ui";
import {useState, type ReactNode} from "react";
import {currencyExponent, currencySymbol, formatCompactHomeAmount, formatHomeAmount, homeCurrency} from "../../../shared/config/money";
import type {CostCategory, FinanceMonth} from "../api/financeMonthRepository";
import type {FinanceMonthController} from "../controllers/useFinanceMonthController";

type CostLine = FinanceMonth["costs"]["lines"][number];

const india = "Asia/Kolkata";
const homeSymbol = currencySymbol(homeCurrency).trim();
const monthLong = new Intl.DateTimeFormat("en-IN", {month: "long", timeZone: india});
const monthShort = new Intl.DateTimeFormat("en-IN", {month: "short", timeZone: india});

const costTitles: Record<CostLine["category"], string> = {
  whatsapp: "WhatsApp messages",
  ai: "AI",
  cloud: "Servers and database",
  sms: "Phone checks and SMS",
  ads_meta: "Ads · Meta",
  ads_google: "Ads · Google",
  other: "Other",
};

const costNotes: Partial<Record<CostLine["category"], string>> = {
  ai: "Listings, replies and research",
  cloud: "Firebase and Google Cloud",
  sms: "Sign-in codes",
};

/** Where imported ad spend comes from; the import runs each morning. */
const importedFrom: Partial<Record<CostLine["source"], string>> = {
  meta_api: "From Meta each morning",
  google_ads_api: "From Google Ads each morning",
};

function costSubtitle(line: CostLine): string | undefined {
  const imported = importedFrom[line.source];
  if (imported) return line.note ? `${imported} · ${line.note}` : imported;
  return line.note ?? costNotes[line.category];
}

/** Costs entered by hand; ad spend comes from the ad platforms. */
const editable = new Set<CostLine["category"]>(["whatsapp", "ai", "cloud", "sms", "other"]);

function monthDate(month: string): number {
  const [year, number] = month.split("-").map(Number);
  return Date.UTC(year, number - 1, 15);
}

function monthName(month: string): string {
  return `${monthLong.format(monthDate(month))} ${month.slice(0, 4)}`;
}

/** The month and the three before it: 2026-10, 2026-09, 2026-08, 2026-07. */
function recentMonths(month: string): string[] {
  const [year, number] = month.split("-").map(Number);
  return [0, 1, 2, 3].map((back) => {
    const date = new Date(Date.UTC(year, number - 1 - back, 1));
    return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, "0")}`;
  });
}

/** The platform's books, in the home currency, whole: "−₹38,500". */
function money(minor: number): string {
  return formatHomeAmount(minor, {whole: true});
}

/** A large amount, short in the home market's own words ("₹1.5L"); in full below 100,000. */
function compact(minor: number): string {
  const major = minor / 10 ** currencyExponent(homeCurrency);
  return Math.abs(major) < 100_000 ? money(minor) : formatCompactHomeAmount(minor);
}

function Line({title, subtitle, amount, action}: {title: string; subtitle?: string; amount: string; action?: ReactNode}) {
  return (
    <CatchIndexRow
      subtitle={subtitle}
      title={title}
      titleVariant="label-action"
      trailing={(
        <CatchStack align="center" direction="row" gap={12}>
          <CatchText as="span" variant="label-action">{amount}</CatchText>
          {action}
        </CatchStack>
      )}
    />
  );
}

/**
 * Finance: every rupee that passed through Catch in a month, line by line. Ticket sales, what
 * Catch earned, what it cost, and what is not Catch's money, with the ledger export for the
 * accountant. The AdminFinance board.
 */
export function FinanceScreen({
  controller,
  latestMonth,
  onExport,
  onOpenBills,
}: {
  controller: FinanceMonthController;
  /** The newest month offered, normally last month. */
  latestMonth: string;
  onExport: () => void;
  onOpenBills: () => void;
}) {
  const {data} = controller;
  const [editing, setEditing] = useState<CostLine | null>(null);
  const header = (
    <CatchWorkspaceHeader
      actions={<CatchButton label={controller.isExporting ? "Exporting" : "Export for the accountant"} onPressed={controller.isExporting ? null : onExport} size="sm" variant="secondary" />}
      note={`every rupee that passed through ${brand.name}`}
      title="Finance"
      views={{
        label: "Month",
        value: controller.month,
        items: recentMonths(latestMonth).map((month) => ({value: month, label: monthName(month)})),
        onChanged: controller.setMonth,
      }}
    />
  );
  if (!data) {
    return (
      <>
        {header}
        <CatchPaneLayout
          main={controller.loadState === "error" ? <CatchEmptyState title="This month could not be loaded" message={controller.loadError ?? undefined}
            actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.retry} />} /> :
            <CatchText as="p" tone="secondary" variant="body-small">Loading the month</CatchText>}
          pattern="feed"
        />
      </>
    );
  }
  const {sales, earned, costs, notCatch} = data;
  const previous = data.series.at(-2) ?? null;
  const growth = previous && previous.salesMinor > 0 ? Math.round((sales.netMinor - previous.salesMinor) * 100 / previous.salesMinor) : null;
  const ads = costs.lines.filter((line) => line.category === "ads_meta" || line.category === "ads_google")
    .reduce((total, line) => total + line.amountMinor, 0);
  const stats: CatchMetricData[] = [
    {label: "Ticket sales", value: compact(sales.netMinor),
      note: growth === null ? `${sales.events} events` : `${growth >= 0 ? "Up" : "Down"} ${Math.abs(growth)}% on ${previous ? monthLong.format(monthDate(previous.month)) : "last month"}`,
      noteTone: growth === null ? "secondary" : growth >= 0 ? "success" : "warning"},
    {label: `${brand.name} earned`, value: money(earned.billedMinor),
      note: sales.netMinor > 0 ? `${(earned.billedMinor * 100 / sales.netMinor).toFixed(1)}% of ticket sales` : "nothing billed"},
    {label: "Costs", value: money(costs.totalMinor), note: ads > 0 ? `${money(ads)} of it ads` : undefined},
    {label: "Left over", value: money(data.leftOverMinor), note: "before salaries", noteTone: data.leftOverMinor >= 0 ? "success" : "danger"},
  ];
  const main = (
    <CatchStack gap={28}>
      <CatchMetricSection label="The month at a glance" metrics={stats} />
      <CatchSection title={`Ticket sales through ${brand.name}`}>
        <Line amount={money(sales.grossMinor)} subtitle={`${sales.events} events by ${sales.organizers} organizers · paid into their own payment accounts`} title="Ticket sales" />
        <Line amount={money(-sales.refundedMinor)} title="Refunds" />
        <Line amount={money(sales.netMinor)} subtitle="What organizers kept before payment fees" title="Net ticket sales" />
      </CatchSection>
      <CatchSection action={{label: "Bills", onPressed: onOpenBills}} title={`What ${brand.name} earned`}>
        <Line amount={money(earned.uncappedMinor)} subtitle={`${earned.billedOrganizers} organizers billed`} title="Commission" />
        {earned.capsAndTermsMinor !== 0 ? (
          <Line
            amount={money(-Math.abs(earned.capsAndTermsMinor))}
            subtitle={`${earned.cappedOrganizers} hit the cap · ${earned.ownTermsOrganizers} on their own terms`}
            title="Caps and own terms"
          />
        ) : null}
        {earned.trialWaivedMinor > 0 ? (
          <Line amount={money(-earned.trialWaivedMinor)} subtitle={`${earned.freeOrganizers} organizers in their free month`} title="Free months" />
        ) : null}
        <Line amount={money(earned.billedMinor)} subtitle={`Billed this month · ${money(earned.paidMinor)} paid so far`} title="Earned" />
        {earned.writtenOffMinor > 0 ? <Line amount={money(-earned.writtenOffMinor)} title="Written off" /> : null}
        {data.messages?.billedMinor ? <Line amount={money(data.messages.billedMinor)}
          subtitle="On this month's bills at what WhatsApp charged. Not earned: it covers the WhatsApp cost below" title="Message charges passed on" /> : null}
      </CatchSection>
      <CatchSection title="What it cost">
        {costs.lines.map((line) => (
          <Line
            action={editable.has(line.category) ? <CatchButton label="Change" onPressed={() => setEditing(line)} size="sm" variant="secondary" /> : undefined}
            amount={money(line.amountMinor)}
            key={line.category}
            subtitle={line.category === "whatsapp" ?
              `${costs.whatsappMessages.toLocaleString("en-IN")} messages${line.source === "estimate" ? " · estimated until the invoice is entered" :
                line.source === "recorded" ? " · recorded message by message until the invoice is entered" : ""}` :
              costSubtitle(line)}
            title={costTitles[line.category]}
          />
        ))}
        {costs.nominatorCreditPaidMinor > 0 ? <Line amount={money(costs.nominatorCreditPaidMinor)} subtitle="Paid to partners on the 10th" title="Nominator credit" /> : null}
        <Line amount={money(costs.totalMinor)} title="Total" />
      </CatchSection>
      <CatchSection title={`Not ${brand.name}'s money`}>
        <Line amount={money(notCatch.providerFeeMinor)} subtitle={`Including ${money(notCatch.providerTaxMinor)} tax. Organizers pay these; shown so they can see their net`} title="Payment fees on ticket sales" />
        <Line
          amount={notCatch.gstRegistered ? money(notCatch.gstMinor) : "—"}
          subtitle={notCatch.gstRegistered ? `Collected on ${brand.name}'s bills` : "Not registered yet, so bills carry none. Settings → Payments"}
          title="GST"
        />
      </CatchSection>
      {controller.actionError ? <CatchText as="p" tone="danger" variant="body-meta">{controller.actionError}</CatchText> : null}
    </CatchStack>
  );
  const aside = (
    <CatchStack gap={28}>
      <CatchSection dividers="none" title={`${brand.name} earned each month`}>
        <CatchBarIndicator
          bars={data.series.map((point) => ({label: monthShort.format(monthDate(point.month)), value: Math.round(point.earnedMinor / 100_000), partial: point.partial}))}
          label={`${brand.name} earned each month, ${homeSymbol} thousand`}
          recipe="chart"
        />
      </CatchSection>
      <CatchSection dividers="none" title="Ticket sales each month">
        <CatchBarIndicator
          bars={data.series.map((point) => ({label: monthShort.format(monthDate(point.month)), value: Math.round(point.salesMinor / 10_000_000), partial: point.partial}))}
          label={`Ticket sales through ${brand.name} each month, ${homeSymbol} lakh`}
          recipe="chart"
        />
      </CatchSection>
      <CatchSection container="tile">
        <CatchIndexRow
          subtitle="Admin keeps the ledger: bills, payments, credit and costs. Each month's export goes into Zoho Books, and the accountant files from there."
          title="The books live with the accountant"
          titleVariant="label-action"
        />
      </CatchSection>
    </CatchStack>
  );
  return (
    <>
      {header}
      <CatchPaneLayout aside={aside} main={main} pattern="feed" />
      {editing ? (
        <CostDialog
          isSaving={controller.isSaving}
          line={editing}
          month={controller.month}
          onClose={() => setEditing(null)}
          onSave={async (amount, note) => {
            if (await controller.saveCost(editing.category as CostCategory, amount, note)) setEditing(null);
          }}
        />
      ) : null}
    </>
  );
}

function CostDialog({line, month, isSaving, onSave, onClose}: {
  line: CostLine;
  month: string;
  isSaving: boolean;
  onSave: (rupees: number | null, note: string | null) => Promise<void>;
  onClose: () => void;
}) {
  const [amount, setAmount] = useState(line.source === "estimate" || line.source === "recorded" ? "" : String(Math.round(line.amountMinor / 100)));
  const [note, setNote] = useState(line.note ?? "");
  const value = amount.trim() === "" ? null : Number(amount.replace(homeSymbol, "").replace(/[,\s]/gu, ""));
  const invalid = value !== null && (!Number.isFinite(value) || value < 0);
  return (
    <CatchDialog
      cancel={{label: "Cancel", onPressed: onClose}}
      confirm={{label: value === null ? "Clear" : "Save", onPressed: isSaving || invalid ? null : () => void onSave(value, note)}}
      message={line.category === "whatsapp" ?
        "Enter the invoice total. Until then Finance shows what was recorded for each message, or an upper bound for a month with none recorded." :
        "Enter the month's total from the provider's invoice. Leave it empty to clear it."}
      onClose={onClose}
      open
      title={`${costTitles[line.category]} for ${monthName(month)}`}
    >
      <CatchStack gap={12}>
        <CatchField
          errorText={invalid ? "Enter an amount, like 4600." : undefined}
          keyboardType="decimal"
          onChanged={setAmount}
          prefixText={homeSymbol}
          recipe="input"
          title="Amount"
          value={amount}
        />
        <CatchField maxLength={200} onChanged={setNote} recipe="input" title="Note" value={note} />
      </CatchStack>
    </CatchDialog>
  );
}
