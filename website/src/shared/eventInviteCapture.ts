/** Where the invitation a page was opened with is kept, for this tab only. */
export const eventInviteStorageKey = "catch:event-invite:v1";

/**
 * Runs before any page code, in both the public render (`app/layout.tsx`)
 * and the private shell (`scripts/next/buildPrivateShell.mjs`). Next lists
 * its loader scripts above it, but they start nothing until the page data
 * further down has arrived; `scripts/next/containerSmoke.mjs` checks that
 * order.
 *
 * An invitation arrives as `#i=<token>`, or as `?il=` on addresses made
 * before that and on links the Host app shares. This takes it out of the
 * address before analytics, an ad tag or error reporting can read the
 * address, and keeps it for the page it opened. Copying the address then
 * shares the page, not somebody's own invitation. After a reload it finds the
 * kept one, so `window.catchEventInvite` always says how this page was opened.
 *
 * Plain browser JavaScript, because it runs before any bundle.
 */
export const eventInviteCaptureScript = `(function () {
  var key = ${JSON.stringify(eventInviteStorageKey)};
  function capture() {
    var at = window.location;
    var fragment = /^#i=(.*)$/.exec(at.hash);
    var query = new URLSearchParams(at.search);
    if (!fragment && !query.has("il")) return;
    var token = query.get("il") || "";
    if (fragment) { try { token = decodeURIComponent(fragment[1]); } catch (error) { token = ""; } }
    query.delete("il");
    var rest = query.toString();
    window.history.replaceState(window.history.state, "", at.pathname + (rest ? "?" + rest : "") + (fragment ? "" : at.hash));
    token = token.trim();
    if (!token || token.length > 180) return;
    var path = at.pathname.replace(/\\/+$/, "");
    window.catchEventInvite = {path: path, token: token};
    try {
      window.sessionStorage.setItem(key, "1");
      window.sessionStorage.setItem(key + ":" + path, token);
    } catch (error) { /* Without storage the invitation lasts until the page is reloaded. */ }
  }
  capture();
  if (!window.catchEventInvite) {
    try {
      var here = window.location.pathname.replace(/\\/+$/, "");
      var kept = window.sessionStorage.getItem(key + ":" + here);
      if (kept) window.catchEventInvite = {path: here, token: kept};
    } catch (error) { /* Nothing was kept. */ }
  }
  window.addEventListener("hashchange", capture);
})();`;
