import {keepPreviousData, useInfiniteQuery, useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useCallback, useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {activityLoggedNotice} from "../model/salesLabels";
import {
  addSalesEvidence,
  getSalesAccount,
  listSalesAccounts,
  listSalesContacts,
  listSalesEvidence,
  listSalesEvidenceProposals,
  recordSalesActivity,
  reviewSalesEvidenceProposal,
  setSalesAccountSuppression,
  setSalesContactability,
  settleSalesDuplicate,
  updateSalesAccount,
  upsertSalesContact,
  upsertSalesOpportunity,
  upsertSalesTask,
  listSalesCustomFields,
  setSalesCustomFieldValue,
} from "../api/salesRepository";
import type {
  SalesContact,
  SalesContactInput,
  SalesDuplicateDecision,
  SalesEvidenceInput,
  SalesEvidenceProposal,
  SalesHoldStatus,
  SalesOpportunity,
  SalesRecordActivityInput,
  SalesResearchStatus,
  SalesTask,
} from "../model/salesTypes";

export type HostTab = "overview" | "conversations" | "deals" | "notes" | "history";

export type HostActivityInput = Pick<SalesRecordActivityInput, "type" | "note" | "channel" | "attestation"> & {occurredAt?: string};
export type NextStepInput = Pick<SalesTask, "kind" | "title" | "dueAt" | "contactId">;
export interface HostEditInput {
  researchStatus: SalesResearchStatus;
  assignedOwnerUid: string | null;
  summary: string;
  nextAction: string;
}
export type PersonInput = Pick<SalesContactInput, "contact" | "relationship" | "importRowId">;
export type EvidenceInput = Omit<SalesEvidenceInput, "organizerId" | "requestId">;
export type DealMoveInput = Pick<SalesOpportunity, "motion" | "ownerUid" | "stage" | "nextStep" | "nextStepAt"> & {transitionReason?: string};

const pageSize = 25;

/**
 * Hosts: the accounts a sales associate works (or the team's), searchable,
 * and one host's page with five tabs: overview, conversations, deals, notes, history.
 * Its everyday work happens there: logging what happened, next steps, moving a deal, research evidence
 * and suggestions, contact reviews, and an account hold.
 */
export function useSalesHostsController({ownerUid, selectedOrganizerId, uid, onError, onNotice}: {
  ownerUid: string | null;
  selectedOrganizerId: string | null;
  /** Who a new next step or deal belongs to. */
  uid: string | null;
  onError: (message: string | null) => void;
  onNotice: (message: string) => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const [query, setQuery] = useState("");
  const [researchStatus, setResearchStatus] = useState<SalesResearchStatus | null>(null);
  const [mineOnly, setMineOnly] = useState(false);
  const [cursors, setCursors] = useState<Array<string | undefined>>([undefined]);
  const [tab, setTab] = useState<HostTab>("overview");
  const cursor = cursors.at(-1);
  const searchWord = query.trim();
  // The server needs one word of at least 2 letters or numbers.
  const validSearch = !searchWord || (searchWord.length <= 80 && /[A-Za-z0-9]{2}/u.test(searchWord));
  const listOwner = ownerUid ?? (mineOnly ? uid : null);
  const hosts = useQuery({
    queryKey: ["sales", "hosts", listOwner, searchWord, researchStatus, cursor ?? null],
    queryFn: () => listSalesAccounts({limit: pageSize, ...(cursor ? {cursor} : {}), ...(listOwner ? {ownerUid: listOwner} : {}),
      ...(searchWord ? {query: searchWord} : {}), ...(researchStatus ? {researchStatus} : {})}),
    enabled: validSearch,
    // The last rows stay on screen while a search or the next page loads.
    placeholderData: keepPreviousData,
  });
  const settled = !hosts.isPlaceholderData;
  const nextCursor = settled ? hosts.data?.nextCursor ?? null : null;
  const host = useQuery({
    queryKey: ["sales", "account", selectedOrganizerId],
    queryFn: () => getSalesAccount(selectedOrganizerId as string),
    enabled: selectedOrganizerId !== null,
  });
  const contacts = useInfiniteQuery({
    queryKey: ["sales", "host-contacts", selectedOrganizerId],
    queryFn: ({pageParam}) => listSalesContacts(selectedOrganizerId as string, pageParam),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (page) => page.nextCursor ?? undefined,
    enabled: selectedOrganizerId !== null,
  });
  const privateFields = useQuery({
    queryKey: ["sales", "custom-fields"],
    queryFn: listSalesCustomFields,
    enabled: selectedOrganizerId !== null && ownerUid === null,
  });
  const evidence = useInfiniteQuery({
    queryKey: ["sales", "host-evidence", selectedOrganizerId],
    queryFn: ({pageParam}) => listSalesEvidence(selectedOrganizerId as string, pageParam),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (page) => page.nextCursor ?? undefined,
    enabled: selectedOrganizerId !== null,
  });
  const suggestions = useInfiniteQuery({
    queryKey: ["sales", "host-suggestions", selectedOrganizerId],
    queryFn: ({pageParam}) => listSalesEvidenceProposals(selectedOrganizerId as string, pageParam),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (page) => page.nextCursor ?? undefined,
    enabled: selectedOrganizerId !== null,
  });
  const logging = useMutation({mutationFn: recordSalesActivity});
  const savingTask = useMutation({mutationFn: upsertSalesTask});
  const savingDeal = useMutation({mutationFn: upsertSalesOpportunity});
  const savingHost = useMutation({mutationFn: updateSalesAccount});
  const savingPerson = useMutation({mutationFn: upsertSalesContact});
  const addingEvidence = useMutation({mutationFn: addSalesEvidence});
  const reviewing = useMutation({mutationFn: reviewSalesEvidenceProposal});
  const holding = useMutation({mutationFn: setSalesAccountSuppression});
  const settling = useMutation({mutationFn: settleSalesDuplicate});
  const reviewingContact = useMutation({mutationFn: setSalesContactability});
  const savingValue = useMutation({mutationFn: setSalesCustomFieldValue});

  const run = useCallback(async <Result,>(action: () => Promise<Result>, notice: string | ((result: Result) => string)) => {
    const operation = beginOperation();
    if (!operation) return false;
    onError(null);
    try {
      const result = await action();
      onNotice(typeof notice === "function" ? notice(result) : notice);
      await queryClient.invalidateQueries({queryKey: ["sales"]});
      return true;
    } catch (error) {
      onError(errorText(error, "The change was not confirmed. Check this host, then try again."));
      return false;
    } finally {
      endOperation(operation);
    }
  }, [beginOperation, endOperation, onError, onNotice, queryClient]);
  const organizerId = selectedOrganizerId as string;

  return {
    query,
    setQuery: (value: string) => { setQuery(value); setCursors([undefined]); },
    validSearch,
    researchStatus,
    setResearchStatus: (value: SalesResearchStatus | null) => { setResearchStatus(value); setCursors([undefined]); },
    mineOnly,
    setMineOnly: (value: boolean) => { setMineOnly(value); setCursors([undefined]); },
    rows: hosts.data?.rows ?? [],
    isLoading: hosts.isLoading,
    isFailed: hosts.isError && !hosts.data,
    /** The rows shown are from before this search or page. */
    isSearching: hosts.isFetching && !settled,
    retry: () => void hosts.refetch(),
    /** How many hosts come before this page. */
    offset: (cursors.length - 1) * pageSize,
    hasNextPage: Boolean(nextCursor),
    hasPreviousPage: cursors.length > 1,
    nextPage: () => { if (nextCursor) setCursors((stack) => [...stack, nextCursor]); },
    previousPage: () => setCursors((stack) => stack.length > 1 ? stack.slice(0, -1) : stack),
    tab, setTab,
    host: host.data ?? null,
    hostFailed: host.isError && !host.data,
    retryHost: () => void host.refetch(),
    contacts: contacts.data?.pages.flatMap((page) => page.rows) ?? [],
    contactsLoading: contacts.isPending,
    contactsFailed: contacts.isError && !contacts.data,
    /** Emails and phones this host's imports listed that are not on a contact yet. */
    importedRoutes: contacts.data?.pages[0]?.importedRoutes ?? [],
    retryContacts: () => void contacts.refetch(),
    hasMoreContacts: contacts.hasNextPage,
    moreContacts: () => void contacts.fetchNextPage(),
    /** Decides the version the person read; a newer one comes back as an error to reload. */
    reviewContact: (contact: SalesContact, expectedRevision: number, status: SalesContact["relationship"]["contactabilityStatus"],
      reason: string, evidenceId: string | null) => run(() => reviewingContact.mutateAsync({organizerId, contactId: contact.contactId,
      expectedRevision, status, reason, requestId: crypto.randomUUID(), ...(status === "draft_reviewed" && evidenceId ? {evidenceId} : {})}),
    "Contact review recorded. No send permission was granted."),
    logActivity: (input: HostActivityInput) => run(() => logging.mutateAsync({occurredAt: new Date().toISOString(), ...input, organizerId,
      requestId: crypto.randomUUID()}), activityLoggedNotice),
    addNextStep: (input: NextStepInput) => run(() => savingTask.mutateAsync({organizerId, requestId: crypto.randomUUID(),
      expectedRevision: 0, task: {...input, ownerUid: uid ?? "", status: "open"}}), "Next step added."),
    completeNextStep: (task: SalesTask) => run(() => savingTask.mutateAsync({organizerId, taskId: task.taskId,
      requestId: crypto.randomUUID(), expectedRevision: task.revision, task: {kind: task.kind, title: task.title,
        dueAt: task.dueAt, ownerUid: task.ownerUid, status: "completed"}}), "Done."),
    /** Moves a deal, or starts one when there is none; a stale revision comes back as an error to reload. */
    saveDeal: (deal: SalesOpportunity | null, {transitionReason, ...fields}: DealMoveInput) => run(() => savingDeal.mutateAsync({
      organizerId, requestId: crypto.randomUUID(), expectedRevision: deal?.revision ?? 0,
      ...(deal ? {opportunityId: deal.opportunityId} : {}), ...(transitionReason ? {transitionReason} : {}),
      fields,
    }), deal ? "Deal moved." : "Deal started."),
    /** Saves the host from what the person opened; a change someone else made comes back as an error to reload. */
    saveHost: (expectedRevision: number, input: HostEditInput) => run(() => savingHost.mutateAsync({organizerId,
      requestId: crypto.randomUUID(), expectedRevision, patch: {
        // A sales associate works their own hosts: they can't reassign one or change its research status.
        ...(ownerUid ? {} : {researchStatus: input.researchStatus, assignedOwnerUid: input.assignedOwnerUid}),
        summary: input.summary.trim() || null, nextAction: input.nextAction.trim() || null,
      }}), "Saved."),
    addPerson: (input: PersonInput) => run(() => savingPerson.mutateAsync({...input, organizerId, requestId: crypto.randomUUID(),
      expectedRevision: 0}), "Added."),
    /** Saves the version the person opened. New ways to reach someone clear their contact review. */
    savePerson: (contact: SalesContact, input: PersonInput) => run(() => savingPerson.mutateAsync({...input, organizerId,
      contactId: contact.contactId, requestId: crypto.randomUUID(), expectedRevision: contact.relationship.revision}), "Saved."),
    evidence: evidence.data?.pages.flatMap((page) => page.rows) ?? [],
    evidenceLoading: evidence.isPending,
    evidenceFailed: evidence.isError && !evidence.data,
    /** The labels the active qualification policy looks for on evidence. */
    evidenceSignals: evidence.data?.pages[0]?.signals ?? [],
    retryEvidence: () => void evidence.refetch(),
    hasMoreEvidence: evidence.hasNextPage,
    moreEvidence: () => void evidence.fetchNextPage(),
    addEvidence: (input: EvidenceInput) => run(() => addingEvidence.mutateAsync({...input, organizerId,
      requestId: crypto.randomUUID()}), "Evidence added."),
    suggestions: suggestions.data?.pages.flatMap((page) => page.rows) ?? [],
    suggestionsFailed: suggestions.isError && !suggestions.data,
    retrySuggestions: () => void suggestions.refetch(),
    hasMoreSuggestions: suggestions.hasNextPage,
    moreSuggestions: () => void suggestions.fetchNextPage(),
    /** Decides the version the person read; a newer one comes back as an error to reload. */
    reviewSuggestion: (proposal: SalesEvidenceProposal, decision: "accept" | "reject", reason: string,
      signalId?: string | null) => run(() => reviewing.mutateAsync({
      organizerId, proposalId: proposal.proposalId, expectedRevision: proposal.revision, decision, reason,
      ...(signalId === undefined ? {} : {signalId}), requestId: crypto.randomUUID()}), decision === "accept" ? "Suggestion accepted." : "Suggestion rejected."),
    setHold: (expectedRevision: number, status: SalesHoldStatus, reason: string) => run(() => holding.mutateAsync({organizerId,
      expectedRevision, status, reason, requestId: crypto.randomUUID()}), "Account hold saved."),
    settleDuplicate: (expectedRevision: number, otherOrganizerId: string, decision: SalesDuplicateDecision, reason: string) =>
      run(() => settling.mutateAsync({organizerId, otherOrganizerId, expectedRevision, decision, reason, requestId: crypto.randomUUID()}),
        decision === "merge" ? "Merged." : decision === "undo" ? "Merge undone. Both hosts are separate again." : "Kept as separate hosts."),
    privateFields: privateFields.data?.rows ?? [],
    privateFieldsLoading: privateFields.isLoading,
    privateFieldsFailed: privateFields.isError && !privateFields.data,
    retryPrivateFields: () => void privateFields.refetch(),
    /** Saves against the revision the person opened; a newer one comes back as an error to reload. */
    saveCustomValue: (fieldId: string, expectedRevision: number, value: string | number | boolean) => run(() => savingValue.mutateAsync({
      organizerId, fieldId, expectedRevision, value, requestId: crypto.randomUUID()}), "Saved."),
    canEditResearch: ownerUid === null,
    isSaving: logging.isPending || savingTask.isPending || savingDeal.isPending || savingHost.isPending || savingPerson.isPending ||
      addingEvidence.isPending || reviewing.isPending || holding.isPending || settling.isPending || reviewingContact.isPending || savingValue.isPending,
  };
}

export type SalesHostsController = ReturnType<typeof useSalesHostsController>;
