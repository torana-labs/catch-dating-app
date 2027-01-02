import {
  CatchButton,
  CatchField,
  CatchStack,
  CatchIndexRow,
  CatchMetaRow,
  CatchPageTabBar,
  CatchPaneLayout,
  CatchSection,
  CatchText,
  CatchTopBar,
  CatchViewport,
  type CatchTopBarProps,
  type CatchMetaEntry,
  type CatchSectionStep,
  CatchAdminLoadBoundary,
} from "@catch/web-ui";
import type {ReactNode} from "react";
import {eventWhenLabel, stepTimeLabel} from "../../../shared/domain/recordDates";
import type {OrganizerOverview} from "../api/organizerRecordsRepository";
import {
  cameFromLabel,
  creditToLabel,
  journeyStepCopy,
  nextStepCopy,
  organizerClaimLabel,
  organizerPageLabel,
  paymentsLabel,
  signupSourceLabel,
  termsLabel,
  type ToneText,
} from "../model/organizerRecordLabels";

export type OrganizerPageTab = "overview" | "page" | "events" | "sales" | "money" | "history";

export interface OrganizerPageLinks {
  /** The Events tab's list, read live by the route. */
  eventsTab: ReactNode;
  /** The Money tab's bills, read live; null for those who cannot open Money. */
  moneyBills: ReactNode;
  /** Null for those who cannot open Payment setup. */
  onOpenTerms: (() => void) | null;
  onCheckForEvents: () => void;
  isCheckingForEvents: boolean;
  /** Pages to read instead of the organizer's own calendar links; empty reads those. */
  eventLinks: string;
  onEventLinksChanged: (value: string) => void;
  eventLinksError: string | null;
  onBack: () => void;
  onTabChanged: (tab: OrganizerPageTab) => void;
  onOpenEvent: (source: "catch" | "imported", eventId: string) => void;
  onOpenSales: () => void;
  onOpenClaim: (requestId: string) => void;
  publicPageUrl: (canonicalPath: string) => string;
}

function fact(label: string, value: string, tone?: ToneText["tone"]): CatchMetaEntry {
  return tone === "success" || tone === "warning" || tone === "danger" ?
    {label, value, tone} : {label, value};
}

function journeySteps(overview: OrganizerOverview, limit?: number): CatchSectionStep[] {
  const steps = limit ? overview.journey.slice(-limit) : overview.journey;
  const next = nextStepCopy(overview.nextStep, overview.salesOwner?.name?.split(/\s+/u)[0] ?? null);
  return [
    ...steps.map((step): CatchSectionStep => {
      const copy = journeyStepCopy(step, overview.organizer.name);
      return {title: copy.title, subtitle: copy.subtitle ?? undefined, meta: stepTimeLabel(step.at), state: "done"};
    }),
    ...(next ? [{title: next.title, subtitle: next.subtitle, meta: "Next", state: "next" as const}] : []),
  ];
}

function SalesRow({overview, onOpenSales}: {overview: OrganizerOverview; onOpenSales: () => void}) {
  const owner = overview.salesOwner?.name;
  const task = overview.nextTask;
  return (
    <CatchIndexRow
      onTap={onOpenSales}
      subtitle={task ? `${task.dueAt ? `${eventWhenLabel(task.dueAt).split(" · ")[0]}: ` : ""}${task.title}` :
        overview.nextAction ?? "No follow-up planned"}
      title={owner ? `${owner} owns it` : "No one in Sales owns it"}
      titleMaxLines={2}
      titleVariant="body-small"
      trailing={<CatchText as="span" tone="primary" variant="label-action">Open in Sales</CatchText>}
    />
  );
}

function overviewFacts(overview: OrganizerOverview): CatchMetaEntry[] {
  const organizer = overview.organizer;
  const page = organizerPageLabel(organizer.pageState);
  const claim = organizerClaimLabel(organizer);
  const payments = paymentsLabel(overview.payments);
  return [
    fact("City", [organizer.cityLabel, organizer.area === organizer.cityLabel ? null : organizer.area]
      .filter(Boolean).join(", ") || "—"),
    fact("Kind", organizer.kindLabel ?? "—"),
    fact("Public page", page.text, page.tone),
    fact("In the app", organizer.appVisibility === "hidden" ? "Hidden" : "Discoverable"),
    overview.pendingClaim ?
      fact("Claim", `Waiting: ${overview.pendingClaim.requesterName ?? "a request"}`, "warning") :
      fact("Claim", claim.text === "Unclaimed" ? "Not claimed yet" : claim.text, claim.tone),
    fact("Sales owner", overview.salesOwner?.name ?? "No one yet"),
    fact("Terms", termsLabel(overview.terms)),
    fact("Payments", payments.text, payments.tone),
  ];
}

function upcoming(overview: OrganizerOverview, links: OrganizerPageLinks) {
  return (
    <CatchSection
      action={{label: "All events", onPressed: () => links.onTabChanged("events")}}
      count={overview.upcomingEventCount}
      empty="No upcoming events."
      title="Upcoming"
    >
      {overview.upcomingEvents.length === 0 ? null : overview.upcomingEvents.map((event) => (
        <CatchIndexRow
          key={event.key}
          onTap={() => links.onOpenEvent(event.source, event.eventId)}
          subtitle={eventWhenLabel(event.startTime)}
          title={event.title}
          titleVariant="body-small"
        />
      ))}
    </CatchSection>
  );
}

function tabBody(tab: OrganizerPageTab, overview: OrganizerOverview, links: OrganizerPageLinks): {main: ReactNode; aside?: ReactNode} {
  switch (tab) {
  case "events":
    return {main: (
      <CatchStack gap={12}>
        {overview.organizer.publishStatus === "published" && overview.organizer.claimState === "unclaimed" ? (
          <CatchStack gap={12}>
            <CatchField
              errorText={links.eventLinksError}
              helperText="Optional. Leave it empty to read the calendar links on the organizer's page."
              inputHint="One link per line"
              maxLines={3}
              onChanged={links.onEventLinksChanged}
              recipe="input"
              title="Pages to read"
              value={links.eventLinks}
            />
            <CatchButton label={links.isCheckingForEvents ? "Checking" : "Check for new events"}
              onPressed={links.isCheckingForEvents || links.eventLinksError ? null : links.onCheckForEvents} variant="secondary" />
          </CatchStack>
        ) : null}
        {links.eventsTab}
      </CatchStack>
    )};
  case "sales":
    return {main: (
      <CatchStack gap={32}>
        <CatchMetaRow entries={[
          fact("Sales owner", overview.salesOwner?.name ?? "No one yet"),
          fact("Next step", overview.nextAction ?? "None written down"),
          fact("Next task", overview.nextTask ? overview.nextTask.title : "None open"),
          fact("Due", overview.nextTask?.dueAt ? eventWhenLabel(overview.nextTask.dueAt) : "—"),
        ]} />
        <SalesRow onOpenSales={links.onOpenSales} overview={overview} />
      </CatchStack>
    )};
  case "money": {
    const payments = paymentsLabel(overview.payments);
    return {main: (
      <CatchStack gap={32}>
        <CatchMetaRow entries={[
          fact("Terms", termsLabel(overview.terms)),
          fact("Payments", payments.text, payments.tone),
          fact("Came from", cameFromLabel(overview.growth)),
          fact("Told us in setup", signupSourceLabel(overview.signupSource)),
          fact("Credit to", creditToLabel(overview.growth)),
          fact("First paid booking", overview.growth?.firstPaidBookingAt ?
            eventWhenLabel(overview.growth.firstPaidBookingAt).split(" · ")[0] : "Not yet"),
        ]} />
        {links.onOpenTerms ? (
          <CatchStack direction="row" gap={12}>
            <CatchButton label="Change terms" onPressed={links.onOpenTerms} variant="secondary" />
          </CatchStack>
        ) : null}
        {links.moneyBills}
      </CatchStack>
    )};
  }
  case "history":
    return {main: <CatchSection dividers="none" timeline={journeySteps(overview)} title="How it got here" />};
  default:
    return {
      main: (
        <CatchStack gap={32}>
          <CatchMetaRow entries={overviewFacts(overview)} />
          {overview.organizer.hasImage ? null : (
            <CatchSection dividers="none" title="No image we have the right to use">
              <CatchText as="p" tone="warning" variant="body-small">
                The page shows the first letter of the name until the organizer claims it and adds photos.
              </CatchText>
            </CatchSection>
          )}
          <CatchSection dividers="none" timeline={journeySteps(overview, 6)} title="How it got here" />
        </CatchStack>
      ),
      aside: (
        <CatchStack gap={32}>
          {overview.pendingClaim ? (
            <CatchSection dividers="none" title="Claim">
              <CatchIndexRow
                onTap={() => links.onOpenClaim(overview.pendingClaim!.requestId)}
                subtitle={overview.pendingClaim.requesterRole ?? undefined}
                title={`${overview.pendingClaim.requesterName ?? "Someone"} asked to claim it`}
                titleVariant="body-small"
                trailing={<CatchText as="span" tone="primary" variant="label-action">Review</CatchText>}
              />
            </CatchSection>
          ) : null}
          {upcoming(overview, links)}
          <CatchSection dividers="none" title="Sales">
            <SalesRow onOpenSales={links.onOpenSales} overview={overview} />
          </CatchSection>
        </CatchStack>
      ),
    };
  }
}

/**
 * One organizer's page in the reading pattern. Overview shows its facts, its journey from
 * nomination to claim, its next events and who owns it in Sales; Page edits the public page;
 * Events, Sales, Money and History each take one part.
 */
export function OrganizerPageScreen({
  links,
  loadError,
  onRetry,
  overview,
  editor,
  tab,
}: {
  links: OrganizerPageLinks;
  loadError: string | null;
  onRetry: () => void;
  overview: OrganizerOverview | null;
  /**
   * The Page tab: its form, what sits beside it, the top bar's Save changes and Discard, and its
   * More menu (Publish, and the public page once there is one).
   */
  editor: {
    main: ReactNode;
    aside: ReactNode;
    topBar: Pick<CatchTopBarProps, "action" | "button">;
    menu: (publicPageHref: string | null) => ReactNode;
  } | null;
  tab: OrganizerPageTab;
}) {
  const canonicalPath = overview?.organizer.publishStatus === "published" ? overview.organizer.canonicalPath : null;
  const publicPageHref = canonicalPath ? links.publicPageUrl(canonicalPath) : null;
  // While editing, Save changes holds the bar's one button and the public page joins the More menu.
  const editing = tab === "page" && editor ? editor : null;
  const top = (
    <CatchTopBar
      action={editing?.topBar.action}
      actions={editing ? editing.menu(publicPageHref) : undefined}
      button={editing ? editing.topBar.button : publicPageHref ? {
        href: publicPageHref,
        label: "Public page",
        newTab: true,
        variant: "secondary",
      } : undefined}
      back={{label: "Back to organizers", onPressed: links.onBack}}
      kicker="Organizers"
      title={overview?.organizer.name ?? "Organizer"}
      variant="tool"
    />
  );
  if (!overview) {
    return (
      <>
        {top}
        <CatchPaneLayout
          main={<CatchAdminLoadBoundary error={loadError} onRetry={onRetry} state={loadError ? "error" : "loading"} what="the organizer">{null}</CatchAdminLoadBoundary>}
          pattern="reading"
        />
      </>
    );
  }
  const tabs = (
    <CatchPageTabBar
      label="Organizer"
      onChanged={(value) => links.onTabChanged(value as OrganizerPageTab)}
      options={[
        {value: "overview", label: "Overview"},
        {value: "page", label: "Page"},
        {value: "events", label: "Events", count: overview.upcomingEventCount},
        {value: "sales", label: "Sales"},
        {value: "money", label: "Money"},
        {value: "history", label: "History"},
      ]}
      selected={tab}
      size="sm"
    />
  );
  if (tab === "page" && editor) {
    // Its own viewport keeps Save, the checks and the changes on screen down a long form.
    return (
      <CatchViewport fill="parent" register="quiet" topBar={top}>
        <CatchPaneLayout
          aside={editor.aside}
          main={<CatchStack gap={28}>{tabs}{editor.main}</CatchStack>}
          pattern="reading"
        />
      </CatchViewport>
    );
  }
  const body = tabBody(tab, overview, links);
  return (
    <>
      {top}
      <CatchPaneLayout
        aside={body.aside}
        main={<CatchStack gap={28}>{tabs}{body.main}</CatchStack>}
        pattern="reading"
      />
    </>
  );
}
