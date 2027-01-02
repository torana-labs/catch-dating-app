import {CatchEmptyState, CatchPageBody, CatchPageTabBar, CatchPaneLayout, CatchTopBar, CatchWorkspaceHeader, useCatchViewport} from "@catch/web-ui";
import type {ReactNode} from "react";
import {useSalesDealsController, useSalesHostName, useSalesHostNames} from "../controllers/useSalesDealsController";
import {useSalesApprovals, useSalesApprovalsController} from "../controllers/useSalesApprovalsController";
import {useSalesHostCommercialController} from "../controllers/useSalesHostCommercialController";
import {useSalesHostsController} from "../controllers/useSalesHostsController";
import {useSalesOutreachController, useSalesOutreachStatus} from "../controllers/useSalesOutreachController";
import {useSalesProposals, useSalesProposalsController} from "../controllers/useSalesProposalsController";
import {useSalesTodayController} from "../controllers/useSalesTodayController";
import {useLeadFollowUps} from "../controllers/useLeadFollowUps";
import {useMyNominationsController} from "../controllers/useMyNominationsController";
import {MyNominationsScreen} from "./MyNominationsScreen";
import {SalesAddHostWorkspace} from "./SalesAddHostWorkspace";
import {SalesDealsScreen} from "./SalesDealsScreen";
import {SalesDemoWorkspace} from "./SalesDemoPanel";
import {renderSalesFitQueueWorkspace} from "./SalesFitQueueWorkspace";
import {renderSalesFunnelWorkspace} from "./SalesFunnelWorkspace";
import {SalesHostsScreen} from "./SalesHostsScreen";
import {SalesIntelligenceWorkspace} from "./SalesIntelligenceWorkspace";
import {SalesMessagesScreen, type SalesMessagesView} from "./SalesMessagesScreen";
import {SalesPartnerAccessWorkspace} from "./SalesPartnerAccessWorkspace";
import {renderSalesPrivacyWorkspace} from "./SalesPrivacyWorkspace";
import {SalesTodayScreen} from "./SalesTodayScreen";

export type SalesScreenArea = "today" | "leads" | "messages" | "hosts" | "deals" | "nominations";

interface Props {
  uid: string | null;
  /** A sales associate sees their own work; the owner sees the team's. */
  ownWorkOnly: boolean;
  isAdminOwner: boolean;
  selectedId: string | null;
  onSelect: (id: string | null) => void;
  onOpenHost: (organizerId: string) => void;
  onOpenHostPage: (organizerId: string, page: "fit" | "privacy" | "demo") => void;
  /** Which of one host's own pages is open. */
  hostPage: "main" | "fit" | "privacy" | "demo" | "add" | "fit-queue";
  messagesView: SalesMessagesView;
  /** Messages to approve or to send, or one message waiting for approval. */
  onOpenMessages: (target: SalesMessagesView | {draftId: string}) => void;
  onOpenOrganizer: (organizerId: string) => void;
  /** Opens one website lead. */
  onOpenLead: (itemId: string) => void;
  /** The website leads list, from the inbox feature through the app shell. */
  leads: ReactNode;
  onAddHost: () => void;
  onOpenFitQueue: () => void;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}

function Today({uid, ownWorkOnly, selectedId, onSelect, onOpenMessages, onOpenLead, onError, onNotice}: Props) {
  const names = useSalesHostNames();
  const followUps = useLeadFollowUps();
  const controller = useSalesTodayController({ownerUid: ownWorkOnly ? uid : null, onError, onNotice,
    selectedTaskId: selectedId, onSelect});
  const approvals = useSalesApprovals({enabled: !ownWorkOnly});
  const proposals = useSalesProposals({enabled: !ownWorkOnly});
  const outreach = useSalesOutreachStatus({enabled: !ownWorkOnly});
  // New hosts come first here, as they do in Messages.
  const toApprove = approvals.data || proposals.data ? {
    waiting: (approvals.data?.waiting ?? 0) + (proposals.data?.waiting ?? 0),
    approvals: [...(proposals.data?.proposals ?? []).map(({proposalId, organizerName}) => ({draftId: proposalId, organizerName})),
      ...(approvals.data?.approvals ?? [])]} : null;
  const messages = ownWorkOnly ? null : {approvals: toApprove,
    approvalsFailed: (approvals.isError && !approvals.data) || (proposals.isError && !proposals.data),
    retryApprovals: () => { void approvals.refetch(); void proposals.refetch(); }, inHand: outreach.data?.inHand ?? [],
    inHandFailed: outreach.isError && !outreach.data, retryInHand: () => void outreach.refetch(), onOpen: onOpenMessages};
  return <SalesTodayScreen model={{...controller, account: controller.account.data ?? null, accountFailed: controller.account.isError && !controller.account.data,
    retryAccount: () => void controller.account.refetch(), names, messages,
    leads: {...followUps, onOpen: onOpenLead}}}
    onSelect={onSelect} selectedTaskId={selectedId} />;
}

/** A host's own page. Privacy asks the owner to type the host's name, so nothing draws until that name is known. */
function HostOwnPage({uid, ownWorkOnly, isAdminOwner, selectedId, hostPage, onOpenHost}: Props) {
  const organizerId = selectedId as string;
  const {name, isLoading} = useSalesHostName(organizerId);
  let body = null;
  if (hostPage === "fit") {
    if (ownWorkOnly) body = <CatchEmptyState icon="locked" title="Only the owner and admins can open this" />;
    else if (!isLoading) body = <SalesIntelligenceWorkspace organizerId={organizerId} organizerName={name ?? "this host"} currentUserUid={uid ?? ""} isAdminOwner={isAdminOwner} />;
  } else if (!isAdminOwner) body = <CatchEmptyState icon="locked" title="Only the owner can open this" />;
  else if (!isLoading && hostPage === "demo") {
    body = <SalesDemoWorkspace key={`${uid}:${organizerId}`} organizerId={organizerId} organizerName={name ?? ""} isAdminOwner currentUserUid={uid ?? ""} />;
  } else if (!isLoading) {
    body = renderSalesPrivacyWorkspace({actorUid: uid ?? "", isAdminOwner, organizerId, ...(name ? {organizerName: name} : {})});
  }
  return <CatchPaneLayout pattern="reading" main={<>
    <CatchWorkspaceHeader title={hostPage === "fit" ? "Fit and outreach" : hostPage === "demo" ? "Private demo" : "Privacy"} kicker={name ? `Sales · ${name}` : "Sales · Hosts"}
      back={{label: "Back to the host", onPressed: () => onOpenHost(organizerId)}} />
    {body}
  </>} />;
}

function FitQueue({uid, ownWorkOnly, onOpenHost, onSelect}: Props) {
  return <CatchPaneLayout pattern="wide-table" main={<>
    <CatchWorkspaceHeader title="Reviewed fit" kicker="Sales · Hosts" back={{label: "Back to hosts", onPressed: () => onSelect(null)}} />
    {ownWorkOnly ? <CatchEmptyState icon="locked" title="Only the owner and admins can open this" /> : renderSalesFitQueueWorkspace(uid ?? "", onOpenHost)}
  </>} />;
}

function Hosts({uid, ownWorkOnly, isAdminOwner, hostPage, selectedId, onSelect, onOpenHost, onOpenOrganizer, onOpenHostPage, onOpenFitQueue, onAddHost, onError, onNotice}: Props) {
  const controller = useSalesHostsController({ownerUid: ownWorkOnly ? uid : null, selectedOrganizerId: selectedId, uid, onError, onNotice});
  const commercial = useSalesHostCommercialController({organizerId: selectedId, opportunities: controller.host?.opportunities ?? [],
    enabled: !ownWorkOnly, onError, onNotice});
  return <><SalesHostsScreen onOpenFitQueue={ownWorkOnly ? null : onOpenFitQueue} onOpenPrivacy={(id) => onOpenHostPage(id, "privacy")} onOpenDemo={(id) => onOpenHostPage(id, "demo")} onOpenFit={(id) => onOpenHostPage(id, "fit")} model={{...controller, uid, isAdminOwner, commercial: ownWorkOnly ? null : commercial,
    renderPartnerAccess: ownWorkOnly ? null : (organizerId, organizerName) =>
      <SalesPartnerAccessWorkspace key={`${uid}:${organizerId}`} actorUid={uid ?? ""} organizerId={organizerId} organizerName={organizerName} />}} onAddHost={onAddHost} onOpenOrganizer={onOpenOrganizer} onSelect={onSelect} selectedOrganizerId={selectedId} />
    {hostPage === "add" ? <SalesAddHostWorkspace canAddExisting={!ownWorkOnly} onAdded={onOpenHost} onClose={() => onSelect(null)} onError={onError} onNotice={onNotice} /> : null}
  </>;
}

function Deals({uid, ownWorkOnly, onOpenHost}: Props) {
  const controller = useSalesDealsController({uid});
  return <SalesDealsScreen model={controller} onOpenHost={onOpenHost} {...(ownWorkOnly ? {} : {companyTotals: renderSalesFunnelWorkspace(uid ?? "")})} />;
}

function Nominations({selectedId, onSelect, onAddHost}: Props) {
  const controller = useMyNominationsController({selectedItemId: selectedId});
  return <MyNominationsScreen model={controller} onNominate={onAddHost} onSelect={onSelect} selectedItemId={selectedId} />;
}

function Messages({selectedId, isAdminOwner, messagesView, onSelect, onOpenMessages, onError, onNotice}: Props) {
  const approvals = useSalesApprovalsController({selectedDraftId: selectedId, onSelect, onError, onNotice});
  const proposals = useSalesProposalsController({canDecide: isAdminOwner, selectedId, onSelect, onError, onNotice});
  const outreach = useSalesOutreachController({onError, onNotice});
  return <SalesMessagesScreen approvals={approvals} proposals={proposals} outreach={outreach} view={messagesView} onView={onOpenMessages}
    selectedDraftId={selectedId} onSelect={onSelect} />;
}

const areaTabs = [
  {value: "today", label: "Today", href: "/sales/today"},
  {value: "leads", label: "Website leads", href: "/sales/leads"},
  {value: "messages", label: "Messages", href: "/sales/messages"},
  {value: "hosts", label: "Hosts", href: "/sales/hosts"},
  {value: "deals", label: "Deals", href: "/sales/deals"},
];

/** The owner's Sales tabs, with how many messages wait for approval. On a phone they take the bar's whole width. */
function SalesTabs({area}: {area: SalesScreenArea}) {
  const {data: approvals} = useSalesApprovals({enabled: true});
  const {data: proposals} = useSalesProposals({enabled: true});
  // Half the total would read as all of it, so a list that is not loaded leaves the count off.
  const waiting = approvals && proposals ? approvals.waiting + proposals.waiting : 0;
  const {sizeClass} = useCatchViewport();
  const tabs = <CatchPageTabBar label="Sales" selected={area} size="sm" fill={false}
    options={areaTabs.map((tab) => tab.value === "messages" && waiting ? {...tab, count: waiting} : tab)} />;
  return sizeClass === "compact" ? <CatchPageBody pt="s3" pb="s0">{tabs}</CatchPageBody> : <CatchTopBar title="Sales" actions={tabs} />;
}

/**
 * The live Sales routes: each area's controller and queries, drawn by its screen. A sales
 * associate has each area in the navigation; the owner has one Sales entry and these tabs.
 */
export function SalesRouteScreen({area, ...props}: Props & {area: SalesScreenArea}) {
  const screen = area === "hosts" ? (props.hostPage === "fit-queue" ? <FitQueue {...props} /> :
    props.selectedId && props.hostPage !== "main" && props.hostPage !== "add" ? <HostOwnPage {...props} /> : <Hosts {...props} />) : area === "deals" ? <Deals {...props} /> :
    area === "messages" ? (props.ownWorkOnly ? <CatchEmptyState icon="locked" title="Only the owner and admins can open this" /> : <Messages {...props} />) : area === "leads" ? props.leads : area === "nominations" ? <Nominations {...props} /> : <Today {...props} />;
  if (props.ownWorkOnly || area === "nominations") return <>{screen}</>;
  return <>
    <SalesTabs area={area} />
    {screen}
  </>;
}
