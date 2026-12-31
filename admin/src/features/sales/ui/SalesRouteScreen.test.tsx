import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {SalesRouteScreen} from "./SalesRouteScreen";

const mocks = vi.hoisted(() => ({hostName: vi.fn(), privacy: vi.fn(() => null), demo: vi.fn(() => null), fit: vi.fn(() => null),
  funnel: vi.fn(() => null), fitQueue: vi.fn(() => null), messages: vi.fn(() => null), approvals: vi.fn(), proposals: vi.fn(), addHost: vi.fn(() => null), deals: vi.fn(() => null)}));
const hostsController = {host: null};
vi.mock("../controllers/useSalesDealsController", () => ({useSalesHostName: mocks.hostName, useSalesHostNames: vi.fn(), useSalesDealsController: () => ({})}));
vi.mock("./SalesFunnelWorkspace", () => ({renderSalesFunnelWorkspace: mocks.funnel}));
vi.mock("./SalesFitQueueWorkspace", () => ({renderSalesFitQueueWorkspace: mocks.fitQueue}));
vi.mock("./SalesAddHostWorkspace", () => ({SalesAddHostWorkspace: mocks.addHost}));
vi.mock("../controllers/useSalesHostsController", () => ({useSalesHostsController: () => hostsController}));
vi.mock("../controllers/useSalesHostCommercialController", () => ({useSalesHostCommercialController: () => null}));
vi.mock("../controllers/useSalesApprovalsController", () => ({useSalesApprovals: mocks.approvals, useSalesApprovalsController: () => ({})}));
vi.mock("../controllers/useSalesProposalsController", () => ({useSalesProposals: mocks.proposals, useSalesProposalsController: () => ({})}));
vi.mock("../controllers/useSalesOutreachController", () => ({useSalesOutreachController: () => ({}), useSalesOutreachStatus: () => ({})}));
vi.mock("./SalesMessagesScreen", () => ({SalesMessagesScreen: mocks.messages}));
vi.mock("./SalesHostsScreen", () => ({SalesHostsScreen: () => null}));
vi.mock("./SalesDealsScreen", () => ({SalesDealsScreen: mocks.deals}));
vi.mock("./SalesPrivacyWorkspace", () => ({renderSalesPrivacyWorkspace: mocks.privacy}));
vi.mock("./SalesDemoPanel", () => ({SalesDemoWorkspace: mocks.demo}));
vi.mock("./SalesIntelligenceWorkspace", () => ({SalesIntelligenceWorkspace: mocks.fit}));

afterEach(cleanup);
beforeEach(() => { vi.clearAllMocks(); mocks.hostName.mockReturnValue({name: "Harbor", isLoading: false});
  mocks.approvals.mockReturnValue({data: {waiting: 2}});
  mocks.proposals.mockReturnValue({data: {waiting: 3, proposals: []}}); });

const noop = vi.fn();
const draw = (hostPage: "fit" | "privacy" | "demo" | "add" | "fit-queue", isAdminOwner = true, ownWorkOnly = false) => render(<SalesRouteScreen area="hosts" hostPage={hostPage} isAdminOwner={isAdminOwner} ownWorkOnly={ownWorkOnly}
  uid="owner" selectedId="harbor" onSelect={noop} onOpenHost={noop} onOpenLead={noop} leads={null} onOpenHostPage={noop} messagesView="approve" onOpenMessages={noop} onOpenFitQueue={noop} onOpenOrganizer={noop} onAddHost={noop} onError={noop} onNotice={noop} />);

it("gives privacy the host's name, because the owner has to type it to confirm", () => {
  draw("privacy");
  expect(mocks.privacy).toHaveBeenCalledWith(expect.objectContaining({organizerId: "harbor", organizerName: "Harbor"}));
});

it("doesn't draw privacy until the name is known", () => {
  mocks.hostName.mockReturnValue({name: null, isLoading: true});
  draw("privacy");
  expect(mocks.privacy).not.toHaveBeenCalled();
});

it("opens privacy without a name for a restricted host, which can't be read", () => {
  mocks.hostName.mockReturnValue({name: null, isLoading: false});
  draw("privacy");
  expect(mocks.privacy).toHaveBeenCalledWith(expect.not.objectContaining({organizerName: expect.anything()}));
});

it("opens the demo for the owner, and neither page for anyone else", () => {
  draw("demo");
  expect(mocks.demo).toHaveBeenCalled();
  cleanup();
  vi.clearAllMocks();
  draw("privacy", false);
  expect(screen.getByText("Only the owner can open this")).toBeTruthy();
  expect(mocks.privacy).not.toHaveBeenCalled();
});

it("opens fit and outreach for an admin but not for a sales associate", () => {
  draw("fit", false);
  expect(mocks.fit).toHaveBeenCalledWith(expect.objectContaining({organizerId: "harbor", organizerName: "Harbor", isAdminOwner: false}), undefined);
  cleanup();
  vi.clearAllMocks();
  draw("fit", false, true);
  expect(mocks.fit).not.toHaveBeenCalled();
  expect(screen.getByText("Only the owner and admins can open this")).toBeTruthy();
});

it("gives the reviewed fit queue to the team but not to a sales associate", () => {
  draw("fit-queue");
  expect(mocks.fitQueue).toHaveBeenCalled();
  cleanup();
  vi.clearAllMocks();
  draw("fit-queue", false, true);
  expect(mocks.fitQueue).not.toHaveBeenCalled();
  expect(screen.getByText("Only the owner and admins can open this")).toBeTruthy();
});

it("opens adding a host, limited to nominating for a sales associate", () => {
  render(<SalesRouteScreen area="hosts" hostPage="add" isAdminOwner={false} ownWorkOnly uid="staff" selectedId={null} onSelect={noop} onOpenHost={noop} onOpenLead={noop} leads={null}
    onOpenHostPage={noop} messagesView="approve" onOpenMessages={noop} onOpenFitQueue={noop} onOpenOrganizer={noop} onAddHost={noop} onError={noop} onNotice={noop} />);
  expect(mocks.addHost).toHaveBeenCalledWith(expect.objectContaining({canAddExisting: false}), undefined);
});

it("shows company totals on Deals to the team, not to a sales associate", () => {
  const deals = (ownWorkOnly: boolean) => render(<SalesRouteScreen area="deals" hostPage="main" isAdminOwner={false} ownWorkOnly={ownWorkOnly} uid="staff" selectedId={null} onSelect={noop}
    onOpenHost={noop} onOpenLead={noop} leads={null} onOpenHostPage={noop} messagesView="approve" onOpenMessages={noop} onOpenFitQueue={noop} onOpenOrganizer={noop} onAddHost={noop} onError={noop} onNotice={noop} />);
  deals(true);
  expect(mocks.funnel).not.toHaveBeenCalled();
  cleanup();
  deals(false);
  expect(mocks.funnel).toHaveBeenCalled();
});

it("counts new hosts and other messages waiting for approval on their tab, for the team only", () => {
  const messages = (ownWorkOnly: boolean) => render(<SalesRouteScreen area="messages" hostPage="main" isAdminOwner={false} ownWorkOnly={ownWorkOnly} uid="staff"
    selectedId="draft-1" onSelect={noop} onOpenHost={noop} onOpenLead={noop} leads={null} onOpenHostPage={noop} messagesView="approve" onOpenMessages={noop} onOpenFitQueue={noop}
    onOpenOrganizer={noop} onAddHost={noop} onError={noop} onNotice={noop} />);
  messages(false);
  expect(screen.getByRole("tab", {name: /^Messages\s*5$/u}).getAttribute("aria-selected")).toBe("true");
  expect(mocks.messages).toHaveBeenCalledWith(expect.objectContaining({selectedDraftId: "draft-1", view: "approve"}), undefined);
  cleanup();
  vi.clearAllMocks();
  messages(true);
  expect(mocks.messages).not.toHaveBeenCalled();
  expect(screen.getByText("Only the owner and admins can open this")).toBeTruthy();
});

it("leaves the Messages count off when either list could not be loaded, rather than showing part of it", () => {
  mocks.proposals.mockReturnValue({isError: true});
  render(<SalesRouteScreen area="messages" hostPage="main" isAdminOwner={false} ownWorkOnly={false} uid="staff" selectedId={null} onSelect={noop}
    onOpenHost={noop} onOpenLead={noop} leads={null} onOpenHostPage={noop} messagesView="approve" onOpenMessages={noop} onOpenFitQueue={noop} onOpenOrganizer={noop}
    onAddHost={noop} onError={noop} onNotice={noop} />);
  expect(screen.getByRole("tab", {name: /^Messages$/u})).toBeTruthy();
});

it("calls a host whose name could not be read \"this host\"", () => {
  mocks.hostName.mockReturnValue({name: null, isLoading: false});
  draw("fit");
  expect(mocks.fit).toHaveBeenCalledWith(expect.objectContaining({organizerName: "this host"}), undefined);
});
