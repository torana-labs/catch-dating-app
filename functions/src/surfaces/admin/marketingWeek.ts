import type {EventPublicPageDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {BRAND} from "../../platform/generated/brand";
import {readRecords} from
  "../../platform/records/checkedReads";
import {validateEventPublicPageDocument} from
  "../../platform/generated/validators/eventPublicPageDocument";

/**
 * The events Marketing can post about: the public event pages of the next
 * seven days, exactly as visitors see them, so nothing private can reach a
 * post. Nothing here is stored; review decisions are laid over it.
 */

export const marketingWeekDays = 7;
/** More public events in one week than anyone can review by hand. */
export const marketingWeekReadLimit = 200;
const picksPerCity = 12;
const dayMillis = 24 * 60 * 60 * 1000;

type Data = Record<string, unknown>;

export interface MarketingDecision {
  decision: string;
  note: string | null;
  reviewer: string;
  reviewedAt: string | null;
  edits: Data;
}

export interface MarketingWeek {
  weekStart: string;
  weekEnd: string;
  events: Data[];
  sets: Data[];
  duplicateGroups: number;
}

/**
 * Reads the public pages of the coming week, soonest first.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Date} now Clock.
 * @return {Promise<EventPublicPageDocument[]>} Pages, cancelled left out.
 */
export async function readMarketingWeekPages(
  db: FirebaseFirestore.Firestore,
  now: Date
): Promise<EventPublicPageDocument[]> {
  const end = new Date(now.getTime() + marketingWeekDays * dayMillis);
  const snapshot = await db.collection("eventPublicPage")
    .where("item.event.startTime", ">=", now.toISOString())
    .where("item.event.startTime", "<", end.toISOString())
    .orderBy("item.event.startTime", "asc")
    .limit(marketingWeekReadLimit)
    .get();
  return readRecords(snapshot.docs, validateEventPublicPageDocument)
    .map(({data}) => data)
    .filter((page) => page.cancelled !== true);
}

/** The state a stored decision leaves its target in. */
export function reviewStateOf(decision: string | undefined): string {
  switch (decision) {
  case "approve":
  case "export_ready": return "approved";
  case "hold": return "held";
  case "reject": return "rejected";
  case "needs_changes": return "needs_changes";
  default: return "new";
  }
}

function latestDecisionOf(decision: MarketingDecision | undefined) {
  if (!decision) return null;
  const {note, reviewer, reviewedAt} = decision;
  return {decision: decision.decision, note, reviewer, reviewedAt};
}

function dayKey(at: Date, timeZone: string): string {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone, year: "numeric", month: "2-digit", day: "2-digit",
  }).format(at);
}

function label(at: Date, timeZone: string,
  options: Intl.DateTimeFormatOptions): string {
  return new Intl.DateTimeFormat("en-US", {timeZone, ...options}).format(at);
}

/** The first sentence of the event's own public description. */
export function firstSentence(summary: string): string {
  const text = summary.replace(/\s+/gu, " ").trim();
  const sentence = /^.*?[.!?](?=\s|$)/u.exec(text)?.[0] ?? text;
  if (sentence.length <= 140) return sentence;
  const cut = sentence.slice(0, 139);
  return `${cut.slice(0, Math.max(cut.lastIndexOf(" "), 80)).trimEnd()}…`;
}

function slug(value: string): string {
  return value.normalize("NFKD").replace(/[\u0300-\u036f]/gu, "")
    .toLowerCase().replace(/[^a-z0-9]+/gu, "-").replace(/^-+|-+$/gu, "");
}

function candidateOf(
  page: EventPublicPageDocument,
  decision: MarketingDecision | undefined
): Data {
  const {event} = page.item;
  const zone = event.timezone ?? "Asia/Kolkata";
  const start = new Date(event.startTime);
  const priceHidden = "priceHidden" in event && event.priceHidden === true;
  const photo = "photoUrl" in event ? event.photoUrl ?? null : null;
  const sourceUrl = page.item.source === "external" ?
    page.item.event.sourceHref :
    `${BRAND.web.origin}${page.path}`;
  const warnings = [
    ...(page.capacity.state === "full" ? ["Full"] : []),
    ...(priceHidden ? ["Price not public yet"] : []),
    ...(photo ? [] : ["No photo"]),
    ...(page.item.source === "external" ?
      ["Hosted elsewhere: check it is still on"] : []),
  ];
  // A post does its job when the event is bookable and looks like something.
  const score = (page.capacity.state === "full" ? 0 : 4) +
    (photo ? 2 : 0) + (page.organizer.verified ? 2 : 0) +
    (priceHidden ? 0 : 1);
  return {
    id: page.eventId,
    normalizedEventKey: [event.title, event.location,
      dayKey(start, zone)].map(slug).join("|"),
    title: event.title,
    category: event.activityKind,
    organizerName: page.organizer.name,
    neighborhood: page.organizer.city,
    venue: event.location,
    startDate: label(start, zone,
      {weekday: "short", day: "numeric", month: "short"}),
    endDate: null,
    time: label(start, zone, {hour: "numeric", minute: "2-digit"}),
    price: priceHidden ? "" : event.priceLabel,
    sourceResultIds: [],
    sourceUrl,
    sourceLabel: page.item.source === "external" ?
      page.item.event.sourceLabel : BRAND.name,
    photoUrl: photo,
    reviewState: reviewStateOf(decision?.decision),
    requiresVerification: page.item.source === "external",
    publicDescription: event.summary,
    sourceCoverage: {
      sourceResultIds: [], matchedSourceResults: 0,
      hasSourceUrl: true, hasManualInstagramReference: false,
    },
    sourceStatus: "source_backed",
    publishability: "publishable_after_approval",
    score,
    warnings,
    latestDecision: latestDecisionOf(decision),
  };
}

/** Refused or held: still shown, so it can be undone, but never posted. */
export function leftOut(item: Data): boolean {
  return item.reviewState === "rejected" || item.reviewState === "held";
}

/** Approved, then undecided, then left out. */
function standing(event: Data): number {
  if (event.reviewState === "approved") return 0;
  return leftOut(event) ? 2 : 1;
}

/** By standing, then the best score; one activity never fills the top. */
function ranked(events: Data[]): Data[] {
  const byScore = [...events].sort((left, right) =>
    standing(left) - standing(right) ||
    Number(right.score) - Number(left.score));
  const seen = new Map<unknown, number>();
  return byScore
    .map((event, index) => {
      const turn = seen.get(event.category) ?? 0;
      seen.set(event.category, turn + 1);
      return {event, index, turn};
    })
    .sort((left, right) =>
      standing(left.event) - standing(right.event) ||
      left.turn - right.turn || left.index - right.index)
    .map(({event}) => event);
}

/** The same title, place and day listed twice: the better one stays. */
function withoutDuplicates(events: Data[]): {kept: Data[]; groups: number} {
  const groups = new Map<unknown, Data[]>();
  for (const event of events) {
    const group = groups.get(event.normalizedEventKey) ?? [];
    groups.set(event.normalizedEventKey, [...group, event]);
  }
  const kept = [...groups.values()].map((group) => {
    const best = ranked(group)[0]!;
    return {...best, dedupe: {
      normalizedEventKey: best.normalizedEventKey,
      canonicalCandidateId: best.id,
      duplicateCandidateIds: group.filter((event) => event.id !== best.id)
        .map((event) => event.id),
    }};
  });
  return {
    kept,
    groups: [...groups.values()].filter((group) => group.length > 1).length,
  };
}

/** The id a review of one event's place in the post is stored under. */
export function pickIdOf(eventId: string): string {
  return `pick-${eventId}`;
}

/**
 * Turns the week's public pages and what was decided about them into the
 * events and the per-city shortlists Marketing shows.
 * @param {EventPublicPageDocument[]} pages The week's public pages.
 * @param {Map<string, MarketingDecision>} decisions By `type:id`.
 * @param {Date} now Clock.
 * @return {MarketingWeek} The week.
 */
export function buildMarketingWeek(
  pages: readonly EventPublicPageDocument[],
  decisions: ReadonlyMap<string, MarketingDecision>,
  now: Date
): MarketingWeek {
  const zone = "Asia/Kolkata";
  const weekStart = dayKey(now, zone);
  const weekEnd = dayKey(
    new Date(now.getTime() + marketingWeekDays * dayMillis), zone);
  const {kept: events, groups} = withoutDuplicates(pages.map((page) =>
    // Reviewing an event's place in the post reviews the event.
    candidateOf(page,
      decisions.get(`recommendation_item:${pickIdOf(page.eventId)}`) ??
      decisions.get(`event_candidate:${page.eventId}`))));
  const cities = new Map<string, Data[]>();
  for (const event of events) {
    const city = String(event.neighborhood);
    cities.set(city, [...cities.get(city) ?? [], event]);
  }
  const sets = [...cities.entries()]
    .sort(([leftCity, left], [rightCity, right]) =>
      right.length - left.length || leftCity.localeCompare(rightCity))
    .map(([city, members]) => {
      const cityId = slug(city) || "elsewhere";
      return {
        id: `${cityId}-${weekStart}`,
        cityId,
        cityLabel: city,
        weekStart,
        weekEnd,
        tone: "event_highlights",
        title: city ? `${city} plans this week` : "Plans this week",
        status: "draft",
        reviewState: "new",
        items: ranked(members).slice(0, picksPerCity).map((event, index) => {
          const id = pickIdOf(String(event.id));
          const decision = decisions.get(`recommendation_item:${id}`);
          const edited = (field: string, fallback: unknown) => {
            const value = decision?.edits[field];
            return typeof value === "string" && value.trim() ?
              value : fallback;
          };
          return {
            id,
            eventCandidateId: event.id,
            rank: index + 1,
            title: edited("title", event.title),
            category: event.category,
            neighborhood: city,
            score: event.score,
            inclusionReason: edited("inclusionReason",
              firstSentence(String(event.publicDescription ?? ""))),
            warnings: event.warnings,
            reviewState: event.reviewState,
            sourceStatus: event.sourceStatus,
            publishability: event.publishability,
          };
        }),
      };
    });
  return {weekStart, weekEnd, events, sets, duplicateGroups: groups};
}

/** Lays a stored review over a stored post: its state and its saved edits. */
export function reviewedDraft(
  draft: Data, decision: MarketingDecision | undefined): Data {
  if (!decision) return draft;
  const {caption, slides} = decision.edits;
  return {
    ...draft,
    ...(typeof caption === "string" ? {caption} : {}),
    ...(Array.isArray(slides) && slides.length > 0 ? {slides} : {}),
    ...(decision.decision === "export_ready" ? {status: "export_ready"} : {}),
    reviewState: reviewStateOf(decision.decision),
    latestDecision: latestDecisionOf(decision),
  };
}
