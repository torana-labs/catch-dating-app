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

/** The error that measurement `m` of the capture `id` shows unexpectedly, or null. */
export function unexpectedError(id, m, rules) {
  if (expectsError(id, rules)) return null;
  const {widgets = [], reads = []} = m.errorState ?? {};
  if (widgets.length || reads.length) {
    const why = reads.length ? `: ${reads.slice(0, 2).join("; ")}` : "";
    return `shows an error nobody expected (${widgets.join(", ") || "a failed read in words"})${why}`;
  }
  const said = (m.texts ?? []).find(t => !t.hid && t.r[2] > 0 && t.r[3] > 0 &&
    rules.errorState.phrases.some(p => t.t.toLowerCase().replaceAll("’", "'").includes(p)));
  return said ? `shows an error nobody expected (“${said.t}”)` : null;
}
