/* eslint-disable max-len */
import Ajv from "ajv";
import addFormats from "ajv-formats";
import {createAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {linkUrl, newLinkToken} from "../../../platform/links/siteLinks";
import {normalizeInstagram, personKeys} from "../contactEndpoints";
import {salesError} from "../errors";
import {foundingPlacesOpen} from "../foundingOffer";
import {hostHolds} from "../hostDirectory";
import {OUTREACH_TEMPLATES, readTemplates, templateWords, type OutreachSuppressionCheck} from "../outreach";
import {sameHandle} from "../outreachApprovals";
import {TRACKED_LINKS_ENABLED, draftTrackedLink, outreachLinkNotice} from "../outreachLinks";
import {assertSalesMaterialPrivacyOpen, filterSalesPrivacyRows} from "../privacyBoundary";
import {matchingHold, readQualificationPolicy, unmetRule} from "../qualificationPolicy";
import {salesRelationshipId, type EvidenceInput} from "../records";
import {assertValid} from "../schemas";
import {readMessageHistory} from "../sentMessages";
import {hasCurrentDraftContact, personSaidNo} from "../suppression";
import type {SalesAccount, SalesMutationAction, SalesOpportunity, SalesPrincipal} from "../types";
import {currentClauseEvidence, fail, hash, id, object, requestId, text} from "./model";
import {OUTREACH_PROPOSAL_SCHEMA} from "./outreachProposalSchema";
import {generateSalesOutreachDraft} from "./runtime";
import {POLICY_REF, reviewIntelligenceClause, reviewOutreachDraft, saveIntelligenceClause,
  type IntelligenceDeps} from "./service";
import {readRecord, readRecordIfAny, readRecords} from
  "../../../platform/records/checkedReads";
import {validateOrganizerSalesAccountDocument} from
  "../../../platform/generated/validators/organizerSalesAccountDocument";
import {validateSalesOpportunityDocument} from
  "../../../platform/generated/validators/salesOpportunityDocument";
import {validateSalesOutreachProposalDocument} from
  "../../../platform/generated/validators/salesOutreachProposalDocument";

/*
 * A first message to a host, prepared whole: the public account it goes to,
 * the person, the evidence and the exact words. Whoever prepares it learns at
 * once what would stop it. The Owner reads all of it on one screen and decides
 * once.
 *
 * Approving runs the same steps a person could take one by one, in order:
 * accept the evidence, save the public handle, add and review the person,
 * qualify the host, approve the wording, draft, approve the draft. Each step
 * keeps its own checks, so this file can stop a message but never let one
 * past them. Nothing can be sent before the last step, and an approval that
 * stopped halfway can simply be repeated.
 */

export const OUTREACH_PROPOSALS = "salesOutreachProposals";
/** Read by an approval; a delegated client can't change any of these. */
const WAITING = ["pending", "approving"];
const LIST_LIMIT = 25;
const SCAN_LIMIT = 100;
const MAX_EVIDENCE = 50;
const DAY_MS = 86_400_000;
const CLAUSE_DAYS = 60;
const FIRST_MOTION = "first_workflow_pilot";
const CLOSED_STAGES = ["closed_won", "closed_lost"];
/** Holds a proposal can't resolve by itself. */
const BLOCKING_HOLDS = ["archived", "do_not_contact", "on_hold", "identity_review"];

type ProposedEvidence = Omit<EvidenceInput, "organizerId" | "requestId" | "contactId">;

/** What an assistant sends: one host's first message and what it rests on. */
export interface OutreachProposalInput {
  organizerId: string;
  requestId: string;
  instagram?: string;
  /** The saved handle that `instagram` replaces, named so it's deliberate. */
  correctsInstagram?: string;
  person?: {contactId?: string; name?: string; role?: string; sourceUrl?: string};
  evidence: ProposedEvidence[];
  message: {
    observation: string;
    /** Positions in `evidence` that the observation rests on. */
    evidenceIndexes: number[];
    /** Already accepted evidence the observation rests on. */
    evidenceIds?: string[];
    capabilityTemplateId: string;
    ctaTemplateId: string;
  };
}

interface ProposalContent {
  handle: string | null;
  /** The saved handle the Owner is asked to replace with `handle`. */
  correctsHandle?: string | null;
  person: {contactId: string | null; name: string | null; role: string | null;
    sourceUrl: string | null};
  evidence: ProposedEvidence[];
  observation: string;
  evidenceIndexes: number[];
  evidenceIds: string[];
  capabilityTemplateId: string;
  ctaTemplateId: string;
}

export interface OutreachProposal {
  schemaVersion: 1;
  classification: "sales_private";
  proposalId: string;
  organizerId: string;
  revision: number;
  status: "pending" | "approving" | "approved" | "rejected" | "replaced";
  content: ProposalContent;
  /** The words, without the link. */
  text: string;
  contentHash: string;
  /** The link the Owner reads under the words; it only changes with them. */
  linkToken?: string | null;
  materialHash: string;
  createdAt: string;
  createdBy: string;
  clientId: string | null;
  delegationId: string | null;
  reviewedAt: string | null;
  reviewerUid: string | null;
  reviewReason: string | null;
  draftId: string | null;
}

export interface ProposalProblem {
  code: string;
  message: string;
  remedy: string;
}

export interface ProposalDeps {
  db: FirebaseFirestore.Firestore;
  now: () => Date;
  authorize: (tx: FirebaseFirestore.Transaction) => Promise<void>;
  /** Null where the do-not-contact key isn't bound; the queue checks again. */
  suppression: OutreachSuppressionCheck | null;
  /** Overrides TRACKED_LINKS_ENABLED; tests only. */
  trackedLinks?: boolean;
}

/** What an approval needs beyond the intelligence services. */
export interface ProposalReviewDeps extends IntelligenceDeps {
  suppression: OutreachSuppressionCheck;
  /** Runs one ordinary Sales action as the reviewer. */
  act: (action: SalesMutationAction, payload: Record<string, unknown>) => Promise<Record<string, unknown>>;
  /** Saves a host's public handle through the audited organizer edit. */
  saveHandle: (organizerId: string, handle: string, note: string) => Promise<void>;
}

const validate = addFormats(new Ajv({allErrors: true, strict: true}))
  .compile(OUTREACH_PROPOSAL_SCHEMA);
const problem = (code: string, message: string, remedy: string): ProposalProblem =>
  ({code, message, remedy});
const clauseId = (proposal: Pick<OutreachProposal, "proposalId">, kind: string, words: string) =>
  `clause-${hash([proposal.proposalId, kind, words]).slice(0, 32)}`;
const observationClause = (proposal: OutreachProposal) =>
  clauseId(proposal, "observation", proposal.content.observation);
/** Exactly how a draft joins its sentences, so both have the same hash. */
const messageOf = (parts: string[]) => parts.join("\n\n");
const contentHashOf = (words: string) => hash({subject: null, text: words});
const profileUrl = (handle: string) => `https://www.instagram.com/${handle}/`;
const samePerson = (left: unknown, right: string) =>
  String(left).trim().toLowerCase() === right.trim().toLowerCase();

const REPEAT_WORDS = 6;
/** The longest run of words, six or more, that both texts hold. */
function repeatedWords(left: string, right: string): string | null {
  const split = (value: string) => value.match(/[\p{L}\p{N}'’]+/gu) ?? [];
  const words = split(left);
  const other = ` ${split(right).join(" ").toLowerCase()} `;
  let longest = "";
  for (let start = 0; start + REPEAT_WORDS <= words.length; start++) {
    for (let end = start + REPEAT_WORDS; end <= words.length; end++) {
      const run = words.slice(start, end).join(" ");
      if (!other.includes(` ${run.toLowerCase()} `)) break;
      if (run.length > longest.length) longest = run;
    }
  }
  return longest || null;
}

interface Assessment {
  problems: ProposalProblem[];
  /** Worth knowing; none of these stops the message. */
  warnings: ProposalProblem[];
  organizer: Record<string, unknown>;
  account: SalesAccount | undefined;
  handle: string | null;
  /** The saved handle this message asks to replace. */
  replaces: string | null;
  words: string | null;
  person: {contactId: string | null; name: string; role: string; reviewed: boolean};
  evidenceById: Map<string, FirebaseFirestore.DocumentData>;
}

/** Everything that would stop this message now, each with what clears it. */
async function assess(tx: FirebaseFirestore.Transaction, deps: Pick<ProposalDeps, "db" | "now" | "suppression">,
  organizerId: string, content: ProposalContent, proposal: OutreachProposal | null): Promise<Assessment> {
  const {db} = deps;
  const now = deps.now().toISOString();
  const problems: ProposalProblem[] = [];
  const add = (...parts: Parameters<typeof problem>) => {
    problems.push(problem(...parts));
  };
  const [accountSnap, organizerSnap, evidenceSnap, policySnap, templatesSnap, peopleSnap, draftsSnap, fitPolicySnap, history] =
    await Promise.all([
      tx.get(db.collection("organizerSalesAccounts").doc(organizerId)),
      tx.get(db.collection("organizers").doc(organizerId)),
      tx.get(db.collection("salesEvidence").where("organizerId", "==", organizerId).limit(MAX_EVIDENCE + 1)),
      tx.get(db.collection("salesSettings").doc("qualificationPolicy")),
      tx.get(db.collection(OUTREACH_TEMPLATES.collection).doc(OUTREACH_TEMPLATES.id)),
      tx.get(db.collection("salesContactRelationships").where("organizerId", "==", organizerId).limit(26)),
      tx.get(db.collection("salesOutreachDrafts").where("organizerId", "==", organizerId).limit(51)),
      tx.get(db.doc(POLICY_REF)),
      readMessageHistory(tx, db, organizerId),
    ]);
  const account = readRecordIfAny(accountSnap,
    validateOrganizerSalesAccountDocument);
  const organizer = organizerSnap.data() ?? {};
  if (!account || account.classification !== "sales_private" || !organizerSnap.exists) {
    return fail("not-found", "Private Sales account not found.");
  }

  // The host itself.
  for (const hold of hostHolds(account, {instagramHandle: null, people: []})) {
    if (BLOCKING_HOLDS.includes(hold.code)) add(hold.code, hold.reason, hold.remedy);
  }
  if (history.sends.length) {
    add("already_contacted", "This host already has a message on record.",
      "Read its history with hosts.get. This is only for a first message.");
  }
  // An approval that stopped halfway may already have made its own draft.
  const own = proposal ? observationClause(proposal) : null;
  const waitingDraft = draftsSnap.docs.some((doc) => doc.data().status === "pending_review" &&
    !(own && (doc.data().sourceRequest?.observationIds ?? []).includes(own)));
  if (waitingDraft || history.queue.some((entry) => ["ready", "leased"].includes(entry.state) &&
      !(own && draftsSnap.docs.some((doc) => doc.id === entry.draftId &&
        (doc.data().sourceRequest?.observationIds ?? []).includes(own))))) {
    add("message_waiting", "Another message to this host is waiting.",
      "Settle that one first. drafting.drafts shows it.");
  }

  // Where the message goes.
  const saved = typeof organizer.instagramHandle === "string" && organizer.instagramHandle ?
    organizer.instagramHandle : null;
  const corrects = !!saved && !!content.handle && !!content.correctsHandle &&
    sameHandle(saved, content.correctsHandle);
  const handle = corrects ? content.handle : saved ?? content.handle;
  if (!handle) {
    add("no_public_handle", "No Instagram handle is on record.",
      "Send the organizer's own public handle in instagram.");
  } else if (saved && content.handle && !corrects && !sameHandle(saved, content.handle)) {
    add("handle_differs", `This host's handle on record is ${saved}, not ${content.handle}.`,
      `Leave instagram out to use ${saved}. If it's wrong, send correctsInstagram "${saved}" too, and the Owner ` +
      "decides on the change with the message.");
  } else if (!saved || corrects) {
    const claim = (organizer.claim as Record<string, unknown> | undefined)?.state;
    if (claim === "claimed") {
      add("host_is_claimed", "This organizer runs its own page, so only they or an employee set its handle.",
        "Ask an employee to set the handle.");
    }
    const others = await tx.get(db.collection("organizers")
      .where("instagramHandle", "in", [handle, `@${handle}`]).limit(2));
    if (others.docs.some((doc) => doc.id !== organizerId)) {
      add("handle_in_use", "Another host already has this Instagram handle.",
        "They may be the same organizer. An employee settles which host it is.");
    }
  }
  if (deps.suppression) {
    // A correction is checked under both handles, so it can't step around the list.
    const states: string[] = [];
    for (const instagramHandle of corrects ? [handle, saved] : [handle]) {
      states.push((await deps.suppression(tx as unknown as Parameters<OutreachSuppressionCheck>[0], db,
        {name: String(organizer.name ?? account.name), instagramHandle})).state);
    }
    if (states.includes("suppressed")) {
      add("do_not_contact", "This organizer is on the do-not-contact list.", "Don't contact them.");
    } else if (states.some((state) => state !== "clear")) {
      add("do_not_contact_check_unavailable", "The do-not-contact list couldn't be checked.",
        "Try again in a few minutes, with the same requestId.");
    }
  }

  // The person. Without one, the message is to the organizer's own account.
  const people = peopleSnap.docs.map((doc) => doc.data());
  const known = await Promise.all(people.map(async (row) => ({row, name: String((await tx.get(
    db.collection("salesContacts").doc(String(row.contactId)))).data()?.displayName ?? "")})));
  const reviewedPeople: string[] = [];
  for (const {row} of known) {
    if (await hasCurrentDraftContact(db, organizerId, String(row.contactId), now, tx)) {
      reviewedPeople.push(String(row.contactId));
    }
  }
  const wanted = content.person;
  const fallback = `${String(organizer.name ?? account.name)} team`.slice(0, 160);
  const match = wanted.contactId ? known.find(({row}) => row.contactId === wanted.contactId) :
    wanted.name ? known.find(({name}) => samePerson(name, wanted.name as string)) :
      known.find(({row}) => reviewedPeople.includes(String(row.contactId))) ??
        known.find(({name}) => samePerson(name, fallback));
  if (wanted.contactId && !match) {
    add("person_not_found", "That person isn't on record for this host.",
      "Read the host's people with contacts.list, or send their name instead.");
  }
  if (match && ["held", "suppressed"].includes(String(match.row.contactabilityStatus))) {
    add("person_on_hold", "This person is on hold or marked do not contact.",
      "Name someone else, or ask an employee.");
  }
  const endpoints = match?.row.endpoints ?? [];
  if (!problems.some(({code}) => code === "person_on_hold") && await personSaidNo(db, [...new Set([...personKeys(match ? String(match.row.contactId) : null, endpoints, handle),
    ...(corrects ? personKeys(null, [], saved) : [])])], tx)) {
    add("person_do_not_contact", "The person this message goes to asked not to be contacted, here or at another host.",
      "Don't write to them.");
  }
  const person = match ? {contactId: String(match.row.contactId), name: match.name,
    role: String(match.row.role), reviewed: reviewedPeople.includes(String(match.row.contactId))} :
    {contactId: null, name: wanted.name ?? fallback, role: wanted.role ?? "Team account", reviewed: false};

  // The evidence, and whether it would qualify the host.
  const accepted = evidenceSnap.docs.map((doc): FirebaseFirestore.DocumentData => ({...doc.data(), evidenceId: doc.id}));
  const evidenceById = new Map(accepted.map((row) => [String(row.evidenceId), row]));
  const proposed = content.evidence.map((row, index): FirebaseFirestore.DocumentData => ({
    schemaVersion: 1, classification: "sales_private", evidenceId: `proposed-${index}`, organizerId,
    contactId: null, signalId: null, validThrough: null, normalizedValue: null, excerpt: null, ...row,
    reviewedAt: now, reviewerUid: "proposed"}));
  // A repeated approval may already have accepted some of these.
  const rows = [...accepted, ...proposed];
  if (accepted.length + proposed.length > MAX_EVIDENCE) {
    add("too_much_evidence", "This host has more evidence than a review can hold.",
      "Ask an employee to remove what is out of date.");
  }
  for (const [index, row] of content.evidence.entries()) {
    const where = `Evidence ${index + 1}`;
    if (Date.parse(row.observedAt) > Date.parse(now)) {
      add("evidence_date_in_future", `${where} is dated in the future.`, "Send the time you saw it.");
    }
    if (row.validThrough && (Date.parse(row.validThrough) <= Date.parse(now) ||
        Date.parse(row.validThrough) < Date.parse(row.observedAt))) {
      add("evidence_expired", `${where} is out of date.`, "Look again and send what the source says now.");
    }
    if (row.claimKey === "operation" && !row.signalId) {
      add("evidence_needs_signal", `${where} is about how they operate, which needs a signalId.`,
        "Add the signalId that names what you saw.");
    }
  }
  const support = [
    ...content.evidenceIndexes.map((index) => proposed[index]),
    ...content.evidenceIds.map((evidenceId) => evidenceById.get(evidenceId)),
  ];
  if (!support.length) {
    add("observation_needs_evidence", "The opening line rests on no evidence.",
      "Point evidenceIndexes or evidenceIds at what shows it.");
  } else if (support.some((row) => !currentClauseEvidence(row, organizerId, now) || row?.contactId)) {
    add("observation_evidence_not_usable", "The opening line rests on evidence that is missing, out of date or only inferred.",
      "Point it at current evidence you saw directly.");
  }
  if (!policySnap.exists) {
    add("no_qualification_policy", "No qualification rules are set.", "The Owner sets them in Admin, at Settings → Sales.");
  } else if (rows.length <= MAX_EVIDENCE) {
    if (matchingHold(policySnap.data(), organizerId, rows, now)) {
      add("evidence_puts_on_hold", "This evidence puts the host on hold under the Owner's rules.",
        "Send it with evidence.propose instead. An employee decides what to do.");
    }
    const unmet = unmetRule(policySnap.data(), organizerId, rows, now);
    if (unmet) add("not_enough_evidence", unmet.message, unmet.remedy);
  }

  if (fitPolicySnap.exists && fitPolicySnap.data()?.status !== "active") {
    add("fit_policy_not_active", "The saved fit policy isn't active, which stops drafting.",
      "The Owner makes it active in Admin, on a host's Fit and outreach page.");
  }

  // The words.
  const library = readTemplates(templatesSnap.data());
  const template = (kind: "capability" | "cta", templateId: string) => {
    const found = library?.templates.find((row) => row.templateId === templateId && row.kind === kind);
    if (!found) {
      add("template_not_found", `There is no ${kind} template with that ID.`,
        "Read the Owner's templates with outreach.status.");
    }
    return found;
  };
  const capability = template("capability", content.capabilityTemplateId);
  const cta = template("cta", content.ctaTemplateId);
  if ([capability, cta].some((row) => row?.offer === "founding_place") &&
      !await foundingPlacesOpen(tx, db, organizer, now)) {
    add("no_founding_places", "This market has no founding places left.", "Use a template without the founding offer.");
  }
  const [pitch, close] = [capability, cta].map((row) => row ? templateWords(row.text, organizer) : null);
  if ((capability && pitch === null) || (cta && close === null)) {
    add("template_needs_city", "This template names the host's city, and this host has none on record.",
      "Use a template without {city}, or ask an employee to set the host's city.");
  }
  const repeated = pitch ? repeatedWords(content.observation, pitch) : null;
  return {problems, organizer, account, handle, replaces: corrects ? saved : null, person, evidenceById,
    warnings: repeated ? [problem("repeats_template", `Your opening line and the template both say "${repeated}".`,
      "The Owner sees both. Send it again with an opening line only about them.")] : [],
    words: pitch && close ? messageOf([content.observation, pitch, close]) : null};
}

function contentFrom(input: OutreachProposalInput): ProposalContent {
  const handle = input.instagram ? normalizeInstagram(input.instagram) : null;
  if (input.correctsInstagram && !handle) {
    throw salesError("invalid-argument", "correction_needs_handle", "correctsInstagram says which handle is wrong, not the right one.",
      "Send the right handle in instagram.");
  }
  if (input.instagram && !handle) {
    throw salesError("invalid-argument", "endpoint_not_recognized", "That isn't an Instagram handle we can use.",
      "Send the handle, or a link to the organizer's profile.");
  }
  if (input.message.evidenceIndexes.some((index) => index >= input.evidence.length)) {
    throw salesError("invalid-argument", "evidence_index_unknown", "evidenceIndexes points past the evidence you sent.",
      "Count from 0 in the evidence list.");
  }
  const {person = {}, message} = input;
  return {handle,
    // As it is saved, not normalized: a handle that never was one is what gets corrected.
    ...(input.correctsInstagram ? {correctsHandle: input.correctsInstagram.trim().replace(/^@/u, "").toLowerCase()} : {}),
    person: {contactId: person.contactId ?? null, name: person.name?.trim() || null,
      role: person.role?.trim() || null, sourceUrl: person.sourceUrl ?? null},
    evidence: input.evidence, observation: text(message.observation),
    evidenceIndexes: message.evidenceIndexes, evidenceIds: message.evidenceIds ?? [],
    capabilityTemplateId: message.capabilityTemplateId, ctaTemplateId: message.ctaTemplateId};
}

/**
 * Saves one host's first message for the Owner's decision, or answers with
 * what is missing and saves nothing. A newer proposal replaces the one still
 * waiting for the same host.
 */
export async function proposeOutreach(deps: ProposalDeps, principal: SalesPrincipal,
  payload: unknown): Promise<Record<string, unknown>> {
  assertValid(validate, payload);
  const input = payload as OutreachProposalInput;
  const request = requestId(input.requestId);
  const {organizerId} = input;
  const content = contentFrom(input);
  const materialHash = hash({organizerId, content});
  const {db} = deps;
  const collection = db.collection(OUTREACH_PROPOSALS);
  const ref = collection.doc(`proposal-${hash([principal.uid, request]).slice(0, 24)}`);
  return db.runTransaction(async (tx) => {
    await deps.authorize(tx);
    await assertSalesMaterialPrivacyOpen(db, {organizerId}, tx);
    const existing = readRecordIfAny(await tx.get(ref),
      validateSalesOutreachProposalDocument);
    if (existing) {
      if (existing.materialHash !== materialHash) {
        return fail("already-exists", "Request ID belongs to different material.");
      }
      return waitingAnswer(existing, []);
    }
    const [waiting, found] = await Promise.all([
      tx.get(collection.where("organizerId", "==", organizerId).where("status", "in", WAITING).limit(20)),
      assess(tx, deps, organizerId, content, null)]);
    if (waiting.docs.some((doc) => doc.data().status === "approving")) {
      found.problems.push(problem("being_approved", "The Owner is approving a message to this host.",
        "Read drafting.drafts to see how it ends."));
    }
    if (found.problems.length || !found.words) {
      return {status: "not_ready", proposalId: null, text: found.words, problems: found.problems,
        warnings: found.warnings};
    }
    await deps.authorize(tx);
    const now = deps.now().toISOString();
    for (const doc of waiting.docs) {
      tx.update(doc.ref, {status: "replaced", revision: doc.data().revision + 1, reviewedAt: now});
    }
    const proposal: OutreachProposal = {schemaVersion: 1, classification: "sales_private", proposalId: ref.id,
      organizerId, revision: 1, status: "pending", content, text: found.words, contentHash: contentHashOf(found.words),
      linkToken: (deps.trackedLinks ?? TRACKED_LINKS_ENABLED) && !outreachLinkNotice(found.words) ? newLinkToken() : null,
      materialHash, createdAt: now, createdBy: principal.uid, clientId: principal.clientId ?? null,
      delegationId: principal.delegationId ?? null, reviewedAt: null, reviewerUid: null, reviewReason: null,
      draftId: null};
    tx.create(ref, proposal);
    createAdminAuditLogInTransaction(tx, db, principal, {action: "outreach.propose", targetPath: ref.path,
      requestId: request, after: {organizerId, contentHash: proposal.contentHash,
        ...(principal.delegationId ? {delegationId: principal.delegationId} : {})}});
    return waitingAnswer(proposal, found.warnings);
  });
}

/** The whole message as the Owner reads it and as it goes out. */
const readMessage = ({text: words, linkToken}: OutreachProposal): string =>
  linkToken ? `${words}\n\n${linkUrl(linkToken)}` : words;

const waitingAnswer = (proposal: OutreachProposal, warnings: ProposalProblem[]) => ({
  status: "waiting", proposalId: proposal.proposalId, text: readMessage(proposal), problems: [], warnings,
  next: "The Owner reads it in Admin, at Sales → Messages. drafting.drafts shows what they decided."});

/** What became of the proposals, for whoever prepared them. */
export async function proposalOutcomes(db: FirebaseFirestore.Firestore, covers: (organizerId: string) => boolean,
  organizerId: string | null, limit: number): Promise<Array<Record<string, unknown>>> {
  const collection = db.collection(OUTREACH_PROPOSALS);
  const found = organizerId ? await collection.where("organizerId", "==", organizerId).limit(SCAN_LIMIT).get() :
    await collection.orderBy("createdAt", "desc").limit(SCAN_LIMIT).get();
  const rows = readRecords(found.docs, validateSalesOutreachProposalDocument).map(({data}) => data).filter((row) => covers(row.organizerId));
  const open = await filterSalesPrivacyRows(db, rows) as OutreachProposal[];
  return open.sort((a, b) => b.createdAt.localeCompare(a.createdAt)).slice(0, limit).map((row) => ({
    proposalId: row.proposalId, organizerId: row.organizerId, status: row.status, reason: row.reviewReason,
    draftId: row.draftId, createdAt: row.createdAt, reviewedAt: row.reviewedAt,
    // Approved words leave only through outreach.next, under the daily limit.
    text: row.status === "approved" ? null : readMessage(row)}));
}

/** The proposals waiting for a decision, oldest first, each as it would go out. */
export async function listOutreachProposals(deps: Pick<ProposalReviewDeps, "db" | "now" | "authorize" | "suppression">,
  principal: SalesPrincipal, payload: unknown): Promise<Record<string, unknown>> {
  object(payload, []);
  await deps.authorize(principal, false);
  const {db} = deps;
  const found = readRecords((await db.collection(OUTREACH_PROPOSALS).where("status", "in", WAITING).limit(SCAN_LIMIT + 1).get())
    .docs,
  validateSalesOutreachProposalDocument).map(({data}) => data);
  const open = (await filterSalesPrivacyRows(db, found) as OutreachProposal[]).sort((a, b) =>
    a.createdAt.localeCompare(b.createdAt) || a.proposalId.localeCompare(b.proposalId));
  const proposals = await Promise.all(open.slice(0, LIST_LIMIT).map((row) => proposalCard(deps, row)));
  await deps.authorize(principal, false);
  return {proposals, waiting: Math.min(open.length, SCAN_LIMIT), moreWaiting: open.length > SCAN_LIMIT};
}

async function proposalCard(deps: Pick<ProposalReviewDeps, "db" | "now" | "suppression">,
  proposal: OutreachProposal): Promise<Record<string, unknown>> {
  const {content} = proposal;
  const found = await deps.db.runTransaction((tx) =>
    assess(tx, deps, proposal.organizerId, content, proposal));
  const problems = [...found.problems];
  if (found.words !== null && found.words !== proposal.text) problems.push(templateChanged());
  const shown = (row: FirebaseFirestore.DocumentData, supports: boolean, accepted: boolean) => ({
    claimKey: String(row.claimKey), signalId: (row.signalId ?? null) as string | null,
    sourceRef: String(row.sourceRef), observedAt: String(row.observedAt), confidence: String(row.confidence),
    excerpt: (row.excerpt ?? row.normalizedValue ?? null) as string | null,
    inferred: row.basis === "inferred", supports, accepted});
  return {proposalId: proposal.proposalId, organizerId: proposal.organizerId,
    organizerName: String(found.organizer.name ?? proposal.organizerId),
    city: typeof found.organizer.cityName === "string" ? found.organizer.cityName : null,
    recipient: found.handle, addsHandle: !found.organizer.instagramHandle && !!found.handle,
    replacesHandle: found.replaces,
    person: {name: found.person.name, role: found.person.role, isNew: !found.person.contactId},
    observation: content.observation, text: readMessage(proposal), contentHash: proposal.contentHash,
    evidence: [
      ...content.evidence.map((row, index) => shown(row, content.evidenceIndexes.includes(index), false)),
      ...content.evidenceIds.flatMap((evidenceId) => {
        const row = found.evidenceById.get(evidenceId);
        return row ? [shown(row, true, true)] : [];
      })],
    problems: problems.map((row) => row.message), started: proposal.status === "approving",
    createdAt: proposal.createdAt};
}

const templateChanged = () => problem("template_changed", "The Owner's templates changed after this was prepared.",
  "Send it again so the words match.");

/** The Owner's one decision on one proposal: approve, reject, or new words. */
export async function reviewOutreachProposal(deps: ProposalReviewDeps, principal: SalesPrincipal,
  payload: unknown): Promise<Record<string, unknown>> {
  const input = object(payload, ["requestId", "proposalId", "expectedContentHash", "decision", "reason",
    "observation", "recipient"]);
  requestId(input.requestId);
  const proposalId = id(input.proposalId);
  const expected = text(input.expectedContentHash, 64);
  if (principal.clientId) return fail("permission-denied", "An employee decides.");
  await deps.authorize(principal, true);
  const done = await decidedBefore(deps.db, principal, proposalId, expected, input);
  if (done) return done;
  switch (input.decision) {
  case "reject":
    return decide(deps, principal, proposalId, expected, async (tx, proposal, now) => {
      await assertNotQueued(tx, deps.db, proposal);
      return {status: "rejected", reviewReason: text(input.reason, 500), reviewedAt: now, reviewerUid: principal.uid};
    });
  case "edit": {
    const observation = text(input.observation);
    return decide(deps, principal, proposalId, expected, async (tx, proposal) => {
      await assertNotQueued(tx, deps.db, proposal);
      const content = {...proposal.content, observation};
      const {words} = await assess(tx, deps, proposal.organizerId, content, proposal);
      if (!words) return fail("failed-precondition", templateChanged().message);
      return {status: "pending", content, text: words, contentHash: contentHashOf(words),
        linkToken: outreachLinkNotice(words) ? null : proposal.linkToken ?? null};
    });
  }
  case "approve":
    return approve(deps, principal, proposalId, expected,
      input.recipient === null ? null : text(input.recipient, 160));
  default:
    return fail("invalid-argument", "Approve, reject or edit.");
  }
}

/** The answer to a decision that was already saved, when it is sent again because its answer was lost. */
async function decidedBefore(db: FirebaseFirestore.Firestore, principal: SalesPrincipal, proposalId: string,
  expected: string, input: Record<string, unknown>): Promise<Record<string, unknown> | null> {
  const proposal = readRecordIfAny(await db.collection(OUTREACH_PROPOSALS).doc(proposalId).get(),
    validateSalesOutreachProposalDocument);
  if (!proposal || proposal.classification !== "sales_private") return null;
  const mine = proposal.reviewerUid === principal.uid && proposal.contentHash === expected;
  const same = input.decision === "approve" ? mine && proposal.status === "approved" :
    input.decision === "reject" ? mine && proposal.status === "rejected" && proposal.reviewReason === String(input.reason).trim() :
      input.decision === "edit" && proposal.status === "pending" && proposal.contentHash !== expected &&
        proposal.content.observation === input.observation;
  return same ? {proposalId, status: proposal.status, contentHash: proposal.contentHash, draftId: proposal.draftId} : null;
}

/** An approval that stopped at its very last write left the message queued. */
async function assertNotQueued(tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
  proposal: OutreachProposal): Promise<void> {
  if (proposal.status !== "approving") return;
  const own = observationClause(proposal);
  const drafts = await tx.get(db.collection("salesOutreachDrafts").where("organizerId", "==", proposal.organizerId).limit(51));
  if (drafts.docs.some((doc) => doc.data().status === "approved" &&
      (doc.data().sourceRequest?.observationIds ?? []).includes(own))) {
    throw salesError("failed-precondition", "already_queued", "This message was already approved and is ready to send.",
      "Approve it once more to finish.");
  }
}

/** One decision on the exact words the reviewer read. */
async function decide(deps: ProposalReviewDeps, principal: SalesPrincipal, proposalId: string, expected: string,
  change: (tx: FirebaseFirestore.Transaction, proposal: OutreachProposal, now: string) =>
    Promise<Partial<OutreachProposal>>): Promise<Record<string, unknown>> {
  const {db} = deps;
  const ref = db.collection(OUTREACH_PROPOSALS).doc(proposalId);
  return db.runTransaction(async (tx) => {
    await deps.authorize(principal, true);
    const proposal = readRecordIfAny(await tx.get(ref),
      validateSalesOutreachProposalDocument);
    if (!proposal || proposal.classification !== "sales_private") return fail("not-found", "Message not found.");
    await assertSalesMaterialPrivacyOpen(db, {organizerId: proposal.organizerId}, tx);
    if (!WAITING.includes(proposal.status)) {
      return fail("aborted", "This message was already decided or replaced.");
    }
    if (proposal.contentHash !== expected) return fail("aborted", "The message has changed since you opened it.");
    const next = {...proposal, ...await change(tx, proposal, deps.now().toISOString()), revision: proposal.revision + 1};
    tx.set(ref, next);
    createAdminAuditLogInTransaction(tx, db, principal, {action: `outreach.proposal.${next.status}`,
      targetPath: ref.path, after: {organizerId: next.organizerId, contentHash: next.contentHash}});
    return {proposalId, status: next.status, contentHash: next.contentHash, draftId: next.draftId};
  });
}

/** Runs every step behind the approval, then queues the exact words. */
async function approve(deps: ProposalReviewDeps, principal: SalesPrincipal, proposalId: string, expected: string,
  recipient: string | null): Promise<Record<string, unknown>> {
  let ready = null as {proposal: OutreachProposal; found: Assessment} | null;
  await decide(deps, principal, proposalId, expected, async (tx, proposal) => {
    if (proposal.status === "approving" && proposal.reviewerUid !== principal.uid) {
      return fail("failed-precondition", "Another owner started approving this message. They need to finish it.");
    }
    const found = await assess(tx, deps, proposal.organizerId, proposal.content, proposal);
    const [first] = found.words === proposal.text ? found.problems : [...found.problems, templateChanged()];
    if (first) throw salesError("failed-precondition", first.code, first.message, first.remedy);
    if (!recipient || !sameHandle(recipient, found.handle)) {
      throw salesError("aborted", "recipient_changed", "The recipient changed since you opened this message.",
        "Refresh, check who gets it, then approve again.");
    }
    ready = {proposal, found};
    return {status: "approving", reviewerUid: principal.uid};
  });
  if (!ready) return fail("aborted", "The message has changed since you opened it.");
  const draftId = await runApproval(deps, principal, ready.proposal, ready.found);
  return decide(deps, principal, proposalId, expected, async (_tx, _proposal, now) =>
    ({status: "approved", draftId, reviewedAt: now, reviewerUid: principal.uid}));
}

async function runApproval(deps: ProposalReviewDeps, principal: SalesPrincipal, proposal: OutreachProposal,
  found: Assessment): Promise<string> {
  const {db, act} = deps;
  const {organizerId, proposalId, content} = proposal;
  const now = () => deps.now().toISOString();
  const request = (step: string) => `${proposalId}-${step}`;
  const reason = "Checked with the first message.";

  const evidenceIds: string[] = [];
  for (const [index, row] of content.evidence.entries()) {
    const {evidence} = await act("evidence.add", {...row, organizerId, requestId: request(`evidence-${index}`)});
    evidenceIds.push(String((evidence as {evidenceId: string}).evidenceId));
  }
  if ((!found.organizer.instagramHandle || found.replaces) && content.handle) {
    await deps.saveHandle(organizerId, content.handle, "Public handle checked with the first message.");
  }

  let {contactId} = found.person;
  if (!contactId) {
    const added = await act("contacts.upsert", {organizerId, requestId: request("person"), expectedRevision: 0,
      contact: {displayName: found.person.name},
      relationship: {role: found.person.role, decisionInfluence: "unknown", primary: true}});
    contactId = String((added.contact as {contactId: string}).contactId);
  }
  if (!await hasCurrentDraftContact(db, organizerId, contactId, now())) {
    const {evidence} = await act("evidence.add", {organizerId, contactId, requestId: request("person-evidence"),
      claimKey: "identity", sourceType: "public_web", confidence: "medium", observedAt: proposal.createdAt,
      sourceRef: content.person.sourceUrl ?? profileUrl(String(found.handle)),
      excerpt: `${found.person.name}, ${found.person.role}`.slice(0, 500)});
    const relationship = (await db.collection("salesContactRelationships")
      .doc(salesRelationshipId(organizerId, contactId)).get()).data();
    const revision = Number(relationship?.revision ?? 0);
    await act("contacts.setContactability", {organizerId, contactId, requestId: request(`contact-${revision}`),
      expectedRevision: revision, status: "draft_reviewed", reason,
      evidenceId: (evidence as {evidenceId: string}).evidenceId});
  }

  const account = await qualify(deps, organizerId, request);

  const support = [...content.evidenceIndexes.map((index) => evidenceIds[index]), ...content.evidenceIds];
  const clauses = await approveWording(deps, principal, proposal, support);
  const opportunityId = await openDeal(deps, principal, proposal, account);
  const linkToken = proposal.linkToken ?? null;
  const generated = await generateSalesOutreachDraft({...deps, readLinkToken: linkToken,
    trackedLinks: linkToken !== null}, principal, {
    // A host that changed since an earlier attempt needs its own draft.
    requestId: request(`draft-${hash([proposal.contentHash, account.revision]).slice(0, 12)}`),
    sourceRequest: {organizerId, contactId, opportunityId, observationIds: [clauses.observation],
      capabilityIds: [clauses.capability], referenceIds: [], ctaIds: [clauses.cta], channel: "message",
      purpose: "first_message"}});
  if (generated.status !== "completed") {
    throw salesError("unavailable", "still_preparing", "The message is still being prepared.",
      "Approve it again in a few seconds.");
  }
  const {draftId, contentHash} = generated.result as {draftId: string; contentHash: string};
  if (contentHash !== proposal.contentHash) {
    return fail("aborted", "The prepared words differ from the ones you read. Nothing was approved.");
  }
  const stored = (await db.collection("salesOutreachDrafts").doc(draftId).get()).data();
  // One approval covers the words and the link under them, and nothing else.
  if ((draftTrackedLink(stored)?.url ?? null) !== (linkToken && linkUrl(linkToken))) {
    return fail("aborted", "The prepared link differs from the one you read. Nothing was approved.");
  }
  // A repeated approval finds its draft already approved.
  if (stored?.status === "pending_review") {
    await reviewOutreachDraft(deps, principal, {requestId: request("approve"), draftId,
      expectedContentHash: contentHash, factualValidity: "verified", tone: "approved",
      channelReadiness: "manual_copy_only", recipient: found.handle});
  }
  return draftId;
}

/**
 * Qualifies the host under the current rules. One already qualified under them
 * stays as it is, so repeating an approval doesn't make its draft out of date.
 */
async function qualify(deps: ProposalReviewDeps, organizerId: string,
  request: (step: string) => string): Promise<SalesAccount> {
  const read = async () => readRecord(await deps.db.collection("organizerSalesAccounts").doc(organizerId).get(),
    validateOrganizerSalesAccountDocument);
  const account = await read();
  const policy = readQualificationPolicy((await deps.db.collection("salesSettings").doc("qualificationPolicy").get()).data());
  if (account.researchStatus === "qualified" && account.qualificationPolicy?.policyHash === policy.policyHash) return account;
  await deps.act("hosts.update", {organizerId, requestId: request(`qualify-${account.revision}`),
    expectedRevision: account.revision, patch: {researchStatus: "qualified"}});
  return read();
}

/** Saves the three sentences as clauses; the Owner approves the new one. */
async function approveWording(deps: ProposalReviewDeps, principal: SalesPrincipal, proposal: OutreachProposal,
  support: string[]): Promise<Record<"observation" | "capability" | "cta", string>> {
  const {db} = deps;
  const {content, organizerId, proposalId} = proposal;
  const library = readTemplates((await db.collection(OUTREACH_TEMPLATES.collection)
    .doc(OUTREACH_TEMPLATES.id).get()).data());
  const organizer = (await db.collection("organizers").doc(organizerId).get()).data();
  const templateText = (templateId: string) =>
    templateWords(library?.templates.find((row) => row.templateId === templateId)?.text ?? "", organizer) ?? "";
  const until = content.evidence.flatMap((row) => row.validThrough ? [Date.parse(row.validThrough)] : []);
  const validUntil = new Date(Math.min(deps.now().getTime() + CLAUSE_DAYS * DAY_MS, ...until)).toISOString();
  const parts = [
    {kind: "observation", words: content.observation, evidenceIds: support, templateId: undefined},
    {kind: "capability", words: templateText(content.capabilityTemplateId), evidenceIds: support,
      templateId: content.capabilityTemplateId},
    {kind: "cta", words: templateText(content.ctaTemplateId), evidenceIds: [], templateId: content.ctaTemplateId},
  ] as const;
  const ids = {observation: "", capability: "", cta: ""};
  for (const {kind, words, evidenceIds, templateId} of parts) {
    const target = clauseId(proposal, kind, words);
    ids[kind] = target;
    const read = async () => (await db.collection("salesIntelligenceClauses").doc(target).get()).data();
    let clause = await read();
    if (!clause) {
      await saveIntelligenceClause(deps, principal, {requestId: `${proposalId}-${kind}-${target.slice(-8)}`,
        clauseId: target, organizerId, expectedRevision: 0, kind, text: words, evidenceIds, validUntil,
        permission: "not_required", ...(templateId ? {templateId} : {})});
      clause = await read();
    }
    if (clause?.state === "draft") {
      await reviewIntelligenceClause(deps, principal, {requestId: `${proposalId}-ok-${target.slice(-8)}`,
        clauseId: target, expectedRevision: clause.revision, decision: "approve"});
    }
  }
  return ids;
}

/** The host's open deal, or a new one that is ready to contact. */
async function openDeal(deps: ProposalReviewDeps, principal: SalesPrincipal, proposal: OutreachProposal,
  account: SalesAccount): Promise<string> {
  const {organizerId, proposalId, createdAt} = proposal;
  const deals = (await deps.db.collection("salesOpportunities").where("organizerId", "==", organizerId).limit(50).get())
    .docs.map((doc) => readRecord(doc,
      validateSalesOpportunityDocument)).filter((deal) => !CLOSED_STAGES.includes(deal.stage))
    .sort((a, b) => b.updatedAt.localeCompare(a.updatedAt));
  if (deals[0]) return deals[0].opportunityId;
  const {opportunity} = await deps.act("opportunities.upsert", {organizerId, requestId: `${proposalId}-deal`,
    expectedRevision: 0, fields: {motion: FIRST_MOTION, stage: "ready_to_contact",
      ownerUid: account.assignedOwnerUid ?? principal.uid, nextStep: "Send the first message",
      nextStepAt: new Date(Date.parse(createdAt) + DAY_MS).toISOString()}});
  return (opportunity as SalesOpportunity).opportunityId;
}
