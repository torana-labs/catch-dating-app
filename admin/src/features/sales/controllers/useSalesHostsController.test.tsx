import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useSalesHostsController} from "./useSalesHostsController";

const repository = vi.hoisted(() => ({
  listSalesCustomFields: vi.fn(), setSalesCustomFieldValue: vi.fn(), addSalesEvidence: vi.fn(), listSalesEvidence: vi.fn(), listSalesEvidenceProposals: vi.fn(),
  reviewSalesEvidenceProposal: vi.fn(), setSalesAccountSuppression: vi.fn(), setSalesContactability: vi.fn(), settleSalesDuplicate: vi.fn(), listSalesAccounts: vi.fn(), getSalesAccount: vi.fn(), listSalesContacts: vi.fn(),
  recordSalesActivity: vi.fn(), upsertSalesTask: vi.fn(), upsertSalesOpportunity: vi.fn(), updateSalesAccount: vi.fn(), upsertSalesContact: vi.fn()}));
vi.mock("../api/salesRepository", () => repository);

describe("useSalesHostsController", () => {
  afterEach(cleanup);
  beforeEach(() => {
    Object.values(repository).forEach((mock) => mock.mockReset());
    repository.listSalesCustomFields.mockResolvedValue({rows: []});
    repository.listSalesAccounts.mockImplementation(async ({cursor}: {cursor?: string}) => ({
      rows: [{organizerId: cursor ? "older" : "harbor", name: cursor ? "Older" : "Harbor", researchStatus: "qualified"}],
      nextCursor: cursor ? null : "page-2"}));
    repository.getSalesAccount.mockResolvedValue({account: {organizerId: "harbor", revision: 1, researchStatus: "qualified"},
      organizerSummary: {name: "Harbor"}, activities: [], opportunities: [], tasks: []});
    repository.listSalesContacts.mockResolvedValue({rows: [{contactId: "c1", displayName: "Kavya"}]});
    repository.listSalesEvidence.mockResolvedValue({rows: [], nextCursor: null});
    repository.listSalesEvidenceProposals.mockResolvedValue({rows: [], nextCursor: null});
  });

  it("lists a person's hosts, searches and pages, and opens one host", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: "riya", selectedOrganizerId: "harbor", uid: "riya", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(result.current.rows.map((row) => row.organizerId)).toEqual(["harbor"]));
    expect(repository.listSalesAccounts).toHaveBeenCalledWith({limit: 25, ownerUid: "riya"});
    await waitFor(() => expect(result.current.host?.organizerSummary.name).toBe("Harbor"));
    act(() => result.current.nextPage());
    await waitFor(() => expect(result.current.rows.map((row) => row.organizerId)).toEqual(["older"]));
    act(() => result.current.setQuery(" bandra "));
    await waitFor(() => expect(repository.listSalesAccounts).toHaveBeenLastCalledWith({limit: 25, ownerUid: "riya", query: "bandra"}));
    expect(result.current.hasPreviousPage).toBe(false);
    act(() => result.current.setTab("deals"));
    expect(result.current.tab).toBe("deals");
  });

  it("keeps the last rows while a search runs, and never pages from them", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: null, uid: "riya", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(result.current.rows).toHaveLength(1));
    expect(result.current).toMatchObject({hasNextPage: true, offset: 0, isSearching: false});
    let answer!: (value: unknown) => void;
    repository.listSalesAccounts.mockReturnValueOnce(new Promise((resolve) => { answer = resolve; }));
    act(() => result.current.setQuery("bandra"));
    expect(result.current).toMatchObject({isSearching: true, isLoading: false, hasNextPage: false});
    expect(result.current.rows.map((row) => row.organizerId)).toEqual(["harbor"]);
    await act(async () => answer({rows: [], nextCursor: null}));
    await waitFor(() => expect(result.current).toMatchObject({rows: [], isSearching: false, isFailed: false}));
    repository.listSalesAccounts.mockRejectedValueOnce(new Error("Offline"));
    act(() => result.current.setQuery("goa"));
    await waitFor(() => expect(result.current).toMatchObject({rows: [], isFailed: true}));
  });

  it("says what logging a message elsewhere did", async () => {
    const {wrapper} = createQueryHarness();
    const onNotice = vi.fn();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "riya", onError: vi.fn(), onNotice}), {wrapper});
    const log = () => act(async () => { await result.current.logActivity({type: "outreach_sent_manual", note: "Said hello", channel: "instagram_dm",
      attestation: "sent_elsewhere_by_actor"}); });
    repository.recordSalesActivity.mockResolvedValueOnce({closedTaskIds: [], opportunityStage: "contacted", followUpDueAt: "2026-12-27T05:00:00.000Z",
      countsTowardDailyLimit: true});
    await log();
    expect(onNotice).toHaveBeenLastCalledWith("Logged. Deal stage: Contacted. Follow-up due 27 Dec. Counts toward today's limit.");
    repository.recordSalesActivity.mockResolvedValueOnce({alreadyRecorded: true});
    await log();
    expect(onNotice).toHaveBeenLastCalledWith("That was already logged. Nothing changed.");
  });

  it("logs, adds and completes next steps and moves a deal, then reloads the host", async () => {
    const {wrapper} = createQueryHarness();
    const onError = vi.fn();
    const onNotice = vi.fn();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "riya", onError, onNotice}), {wrapper});
    await waitFor(() => expect(result.current.contacts).toHaveLength(1));
    const reads = repository.getSalesAccount.mock.calls.length;

    await act(async () => { await result.current.logActivity({type: "call", note: "Wants a demo"}); });
    expect(repository.recordSalesActivity.mock.calls[0][0]).toMatchObject({organizerId: "harbor", type: "call", note: "Wants a demo"});
    expect(onNotice).toHaveBeenLastCalledWith("Logged.");
    repository.recordSalesActivity.mockResolvedValueOnce({closedTaskIds: ["f1"], opportunityStage: "in_conversation"} as never);
    await act(async () => { await result.current.logActivity({type: "reply", note: "They want a demo"}); });
    expect(onNotice).toHaveBeenLastCalledWith("Logged. Closed 1 follow-up. Deal stage: In conversation.");

    await act(async () => { await result.current.addNextStep({kind: "demo", title: "Demo", dueAt: "2026-11-05T13:30:00.000Z"}); });
    expect(repository.upsertSalesTask.mock.calls[0][0]).toMatchObject({organizerId: "harbor", expectedRevision: 0,
      task: {kind: "demo", title: "Demo", ownerUid: "riya", status: "open"}});

    const task = {taskId: "t1", kind: "demo", title: "Demo", dueAt: null, ownerUid: "dev", status: "open", revision: 4};
    await act(async () => { await result.current.completeNextStep(task as never); });
    expect(repository.upsertSalesTask.mock.calls[1][0]).toMatchObject({taskId: "t1", expectedRevision: 4,
      task: {ownerUid: "dev", status: "completed"}});

    const deal = {opportunityId: "o1", organizerId: "harbor", motion: "expansion", stage: "contacted", ownerUid: "dev", nextStep: "Call", nextStepAt: null, revision: 2};
    await act(async () => { await result.current.saveDeal(deal, {motion: "expansion", ownerUid: "dev", stage: "closed_lost", nextStep: "Stop", nextStepAt: "2026-11-05T13:30:00.000Z", transitionReason: "No budget"}); });
    expect(repository.upsertSalesOpportunity.mock.calls[0][0]).toMatchObject({opportunityId: "o1", expectedRevision: 2,
      transitionReason: "No budget", fields: {motion: "expansion", ownerUid: "dev", stage: "closed_lost"}});
    await act(async () => { await result.current.saveDeal(null, {motion: "first_workflow_pilot", ownerUid: "riya", stage: "new_enquiry", nextStep: "Call", nextStepAt: "2026-11-05T13:30:00.000Z"}); });
    expect(repository.upsertSalesOpportunity.mock.calls[1][0]).toMatchObject({expectedRevision: 0,
      fields: {motion: "first_workflow_pilot", ownerUid: "riya"}});
    await waitFor(() => expect(repository.getSalesAccount.mock.calls.length).toBeGreaterThan(reads));
    expect(onError).not.toHaveBeenCalledWith(expect.any(String));
  });

  it("the team can edit research and owner; a sales associate edits only the summary and next action", async () => {
    const {wrapper} = createQueryHarness();
    const input = {researchStatus: "qualified" as const, assignedOwnerUid: "dev", summary: " Quiz nights ", nextAction: ""};
    const team = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "dev", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    expect(team.result.current.canEditResearch).toBe(true);
    await act(async () => { await team.result.current.saveHost(3, input); });
    expect(repository.updateSalesAccount.mock.calls[0][0]).toMatchObject({organizerId: "harbor", expectedRevision: 3,
      patch: {researchStatus: "qualified", assignedOwnerUid: "dev", summary: "Quiz nights", nextAction: null}});

    const own = renderHook(() => useSalesHostsController({ownerUid: "riya", selectedOrganizerId: "harbor", uid: "riya", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    expect(own.result.current.canEditResearch).toBe(false);
    await act(async () => { await own.result.current.saveHost(3, input); });
    expect(repository.updateSalesAccount.mock.calls[1][0].patch).toEqual({summary: "Quiz nights", nextAction: null});
  });

  it("adds a person as a new contact", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "dev", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    const person = {contact: {displayName: "Kavya"}, relationship: {role: "Founder", decisionInfluence: "decision_maker" as const, primary: true}};
    await act(async () => { await result.current.addPerson(person); });
    expect(repository.upsertSalesContact.mock.calls[0][0]).toMatchObject({...person, organizerId: "harbor", expectedRevision: 0});
  });

  it("pages through people and records a contact review against the revision the person read", async () => {
    repository.listSalesContacts.mockImplementation(async (_organizerId: string, cursor?: string) => cursor ?
      {rows: [{contactId: "c2", displayName: "Ishaan"}]} : {rows: [{contactId: "c1", displayName: "Kavya"}], nextCursor: "next"});
    repository.setSalesContactability.mockResolvedValue({});
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "dev", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(result.current.hasMoreContacts).toBe(true));
    act(() => result.current.moreContacts());
    await waitFor(() => expect(result.current.contacts.map((contact) => contact.contactId)).toEqual(["c1", "c2"]));
    await act(async () => { await result.current.reviewContact(result.current.contacts[0]!, 4, "draft_reviewed", "Checked", "e1"); });
    expect(repository.setSalesContactability.mock.calls[0][0]).toMatchObject({organizerId: "harbor", contactId: "c1", expectedRevision: 4,
      status: "draft_reviewed", reason: "Checked", evidenceId: "e1"});
    await act(async () => { await result.current.reviewContact(result.current.contacts[0]!, 5, "held", "Asked us to wait", null); });
    expect(repository.setSalesContactability.mock.calls[1][0]).not.toHaveProperty("evidenceId");
  });

  it("reports a refused write and leaves the sheet open", async () => {
    const {wrapper} = createQueryHarness();
    const onError = vi.fn();
    repository.upsertSalesOpportunity.mockRejectedValue(new Error("Someone updated this opportunity. Reload before saving."));
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "riya", onError, onNotice: vi.fn()}), {wrapper});
    let done = true;
    await act(async () => { done = await result.current.saveDeal(null, {motion: "first_workflow_pilot", ownerUid: "dev", stage: "new_enquiry", nextStep: "Call", nextStepAt: null}); });
    expect(done).toBe(false);
    expect(onError).toHaveBeenLastCalledWith("Someone updated this opportunity. Reload before saving.");
  });

  it("records evidence, reviews the suggestion the person read, and sets a hold bound to what they opened", async () => {
    const {wrapper} = createQueryHarness();
    const onNotice = vi.fn();
    repository.listSalesEvidence.mockResolvedValue({rows: [{evidenceId: "e1"}], nextCursor: "page-2"});
    repository.listSalesEvidenceProposals.mockResolvedValue({rows: [{proposalId: "p1", revision: 2}], nextCursor: null});
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "dev", onError: vi.fn(), onNotice}), {wrapper});
    await waitFor(() => expect(result.current.evidence).toEqual([{evidenceId: "e1"}]));
    await waitFor(() => expect(result.current.suggestions).toHaveLength(1));
    expect(result.current.hasMoreEvidence).toBe(true);
    await act(async () => { await result.current.addEvidence({claimKey: "identity", sourceType: "human_note", sourceRef: "Call", observedAt: "2026-11-01T00:00:00.000Z", confidence: "low"}); });
    expect(repository.addSalesEvidence.mock.calls[0][0]).toMatchObject({organizerId: "harbor", sourceRef: "Call", requestId: expect.any(String)});
    await act(async () => { await result.current.reviewSuggestion(result.current.suggestions[0]!, "accept", "Checked the page"); });
    expect(repository.reviewSalesEvidenceProposal.mock.calls[0][0]).toMatchObject({organizerId: "harbor", proposalId: "p1",
      expectedRevision: 2, decision: "accept", reason: "Checked the page"});
    expect(onNotice).toHaveBeenCalledWith("Suggestion accepted.");
    await act(async () => { await result.current.setHold(7, "held", "Asked us to pause"); });
    expect(repository.setSalesAccountSuppression.mock.calls[0][0]).toMatchObject({organizerId: "harbor", expectedRevision: 7,
      status: "held", reason: "Asked us to pause"});
    await act(async () => result.current.moreEvidence());
    await waitFor(() => expect(repository.listSalesEvidence).toHaveBeenCalledWith("harbor", "page-2"));
  });

  it("says when evidence or suggestions could not be loaded, and an error from saving comes back as false", async () => {
    const {wrapper} = createQueryHarness();
    const onError = vi.fn();
    repository.listSalesEvidence.mockRejectedValue(new Error("nope"));
    repository.listSalesEvidenceProposals.mockRejectedValue(new Error("nope"));
    repository.setSalesAccountSuppression.mockRejectedValue(new Error("Account changed since review."));
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "dev", onError, onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(result.current.evidenceFailed).toBe(true), {timeout: 5000});
    await waitFor(() => expect(result.current.suggestionsFailed).toBe(true), {timeout: 5000});
    let saved = true;
    await act(async () => { saved = await result.current.setHold(1, "clear", "x"); });
    expect(saved).toBe(false);
    expect(onError).toHaveBeenCalledWith("Account changed since review.");
  });

  it("says when people could not be loaded, and when they are still loading", async () => {
    const {wrapper} = createQueryHarness();
    repository.listSalesContacts.mockRejectedValue(new Error("Offline"));
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "dev", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    expect(result.current).toMatchObject({contactsLoading: true, contactsFailed: false});
    await waitFor(() => expect(result.current).toMatchObject({contactsLoading: false, contactsFailed: true}));
  });

  it("reads and saves private fields for the team, and doesn't ask for them for a sales associate", async () => {
    repository.setSalesCustomFieldValue.mockResolvedValue({});
    const {wrapper} = createQueryHarness();
    const team = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "riya", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(repository.listSalesCustomFields).toHaveBeenCalledOnce());
    await act(async () => { await team.result.current.saveCustomValue("sales.events", 3, 6); });
    expect(repository.setSalesCustomFieldValue.mock.calls[0]?.[0]).toMatchObject({organizerId: "harbor", fieldId: "sales.events",
      expectedRevision: 3, value: 6});
    repository.listSalesCustomFields.mockClear();
    const associate = createQueryHarness();
    renderHook(() => useSalesHostsController({ownerUid: "riya", selectedOrganizerId: "harbor", uid: "riya", onError: vi.fn(), onNotice: vi.fn()}), {wrapper: associate.wrapper});
    await waitFor(() => expect(repository.getSalesAccount).toHaveBeenCalled());
    expect(repository.listSalesCustomFields).not.toHaveBeenCalled();
  });

  it("settles a duplicate against the version the person read", async () => {
    repository.settleSalesDuplicate.mockResolvedValue({});
    const onNotice = vi.fn();
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "riya", onError: vi.fn(), onNotice}), {wrapper});
    await act(async () => { await result.current.settleDuplicate(5, "harbor-2", "merge", "Same founder"); });
    expect(repository.settleSalesDuplicate.mock.calls[0]?.[0]).toMatchObject({organizerId: "harbor", otherOrganizerId: "harbor-2",
      expectedRevision: 5, decision: "merge", reason: "Same founder"});
    expect(onNotice).toHaveBeenCalledWith("Merged.");
  });

  it("logs an activity at the time given, or now", async () => {
    repository.recordSalesActivity.mockResolvedValue({});
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostsController({ownerUid: null, selectedOrganizerId: "harbor", uid: "riya", onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await act(async () => { await result.current.logActivity({type: "call", note: "Earlier", occurredAt: "2026-10-01T10:00:00.000Z"}); });
    expect(repository.recordSalesActivity.mock.calls[0]?.[0]).toMatchObject({occurredAt: "2026-10-01T10:00:00.000Z"});
  });
});
