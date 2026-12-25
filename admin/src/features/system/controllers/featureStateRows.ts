import type {FeatureState, FeatureStateEntry} from "../api/featureStates";

/** The list's groups in reading order: what still needs someone comes before what is on. */
export const featureStateGroups: ReadonlyArray<{state: FeatureState; title: string}> = [
  {state: "test", title: "In test mode"},
  {state: "off", title: "Off, waiting on something"},
  {state: "unfinished", title: "Built, but the last step is missing"},
  {state: "parked", title: "Set aside for now"},
  {state: "on", title: "On"},
];

const audienceLabels: Record<string, string> = {
  everyone: "Everyone", guests: "Guests", hosts: "Hosts", planners: "Planners", staff: "Staff",
};
const waitingLabels: Record<string, string> = {
  engineering: "Engineering", owner: "The owner", provider: "An outside company", legal: "Legal",
  organizer: "An organizer", nobody: "Nobody",
};

function day(value: string): string {
  return new Intl.DateTimeFormat("en", {day: "numeric", month: "short", timeZone: "UTC", year: "numeric"})
    .format(new Date(`${value}T00:00:00Z`));
}

/** When to look at a feature again; a date that has passed says so. */
function reviewText({review}: FeatureStateEntry, today: string): string | null {
  if (review === undefined) return null;
  return review < today ? `Review was due ${day(review)}` : `Look again ${day(review)}`;
}

export function isReviewDue({review}: FeatureStateEntry, today: string): boolean {
  return review !== undefined && review < today;
}

/** The line under a feature's title: who it is for, and when to look again. */
export function featureStateSubtitle(entry: FeatureStateEntry, today: string): string {
  return [audienceLabels[entry.for] ?? entry.for, reviewText(entry, today)].filter(Boolean).join(" · ");
}

export function searchFeatureStates(entries: readonly FeatureStateEntry[], query: string): FeatureStateEntry[] {
  const needle = query.trim().toLowerCase();
  return entries.filter((entry) => needle === "" ||
    [entry.title, audienceLabels[entry.for], entry.why, entry.next, entry.code, ...entry.gates ?? []]
      .some((text) => text?.toLowerCase().includes(needle)));
}

/** What the open feature's pane says. */
export function featureStateFacts(entry: FeatureStateEntry) {
  const facts: Array<{label: string; value: string; wide?: boolean}> = [
    {label: "State", value: featureStateGroups.find(({state}) => state === entry.state)?.title ?? entry.state},
    {label: "For", value: audienceLabels[entry.for] ?? entry.for},
  ];
  if (entry.waitingOn) facts.push({label: "Waiting on", value: waitingLabels[entry.waitingOn] ?? entry.waitingOn});
  if (entry.review) facts.push({label: "Look again", value: day(entry.review)});
  if (entry.why) facts.push({label: "Why", value: entry.why, wide: true});
  if (entry.next) facts.push({label: "Next", value: entry.next, wide: true});
  const switches = (entry.gates ?? []).map((gate) => gate.slice(gate.indexOf(":") + 1));
  if (switches.length > 0) facts.push({label: "Switches", value: switches.join(", "), wide: true});
  if (entry.code) facts.push({label: "Code", value: entry.code, wide: true});
  return facts;
}
