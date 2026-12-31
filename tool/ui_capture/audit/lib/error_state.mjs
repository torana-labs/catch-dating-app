// A picture that shows an error nobody expected is a failed picture: its
// fixture leaves a read unanswered, so it measures the error and not the
// screen. The probe records the app's error states (capture_health.dart).
// A failure a screen draws as a notice is found by its words. What is expected
// is said by the capture's own name or by the rules file.

const words = id => id.split(/[_-]/u);

/** Whether the capture `id` is about something going wrong. */
export function expectsError(id, rules) {
  const E = rules.errorState;
  return id in E.expected || words(id).some(w => E.idWords.includes(w));
}

const named = (id, list) => list.some(w => `_${id}_`.includes(`_${w}_`));
const plain = text => text.toLowerCase().replaceAll("’", "'");
const visible = m => (m.texts ?? []).filter(t => !t.hid && t.r[2] > 0 && t.r[3] > 0);

/**
 * Why the capture `id` does not show the failure it is named for, or null. A
 * failure is an error state, words that say so, or a message under a field.
 */
export function missingError(id, m, rules) {
  const E = rules.errorState;
  if (!named(id, E.showsError) || id in E.silent || m.errorState) return null;
  const pieces = new Map((m.pieces ?? []).map(p => [p.i, p]));
  const inFieldMessage = t => {
    for (let p = pieces.get(t.o); p; p = pieces.get(p.p)) if (p.n === E.fieldMessage) return E.dangerColors.includes(t.c);
    return false;
  };
  const says = t => [...E.phrases, ...E.failurePhrases].some(p => plain(t.t).includes(p)) || inFieldMessage(t);
  return visible(m).some(says) ? null : "is named for an error and shows none";
}

/** The error that measurement `m` of the capture `id` shows unexpectedly, or null. */
export function unexpectedError(id, m, rules) {
  if (expectsError(id, rules)) return null;
  const {widgets = [], reads = []} = m.errorState ?? {};
  if (widgets.length || reads.length) {
    const why = reads.length ? `: ${reads.slice(0, 2).join("; ")}` : "";
    return `shows an error nobody expected (${widgets.join(", ") || "a failed read in words"})${why}`;
  }
  const said = visible(m).find(t => rules.errorState.phrases.some(p => plain(t.t).includes(p)));
  return said ? `shows an error nobody expected (“${said.t}”)` : null;
}
