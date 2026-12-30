// Runs once when the Node server starts, before it serves a request.
export async function register() {
  // Written as `if (nodejs)`, not an early return: only this shape lets `next dev`
  // leave the Node-only import out of its other build, which would fail on it.
  if (process.env.NEXT_RUNTIME === "nodejs") {
    const {installPublicPageCachePromotion} = await import("./src/server/publicPageCacheResponse");
    installPublicPageCachePromotion();
  }
}
