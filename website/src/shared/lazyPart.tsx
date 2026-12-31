import {Component, lazy, Suspense, useState, type ComponentType, type ReactNode} from "react";

/** Leaves out a part whose code could not be loaded, so the rest of the page stays. */
class PartBoundary extends Component<{children: ReactNode}, {failed: boolean}> {
  state = {failed: false};
  static getDerivedStateFromError(error: unknown) {
    if (!(error instanceof PartLoadError)) throw error;
    return {failed: true};
  }
  render() {return this.state.failed ? null : this.props.children;}
}
class PartLoadError extends Error {}

export type LazyPart<P extends object> = ComponentType<P> & {
  /** Loads the part ahead of drawing it: a test, or a hint that it will be needed. */
  preload: () => Promise<void>;
};

/**
 * A part of a page whose code loads only where the part is drawn. The server
 * loads it when it starts, so the part is always in the page's HTML and shows
 * from the first paint; the browser fetches its code and then makes it work,
 * without holding up the rest of the page. A load that fails is tried once
 * more, then the part is left out.
 */
export function lazyPart<P extends object>(load: () => Promise<ComponentType<P>>): LazyPart<P> {
  let loaded: ComponentType<P> | null = null;
  let loading: Promise<ComponentType<P>> | null = null;
  const fetchPart = () => (loading ??= load().catch(load).then((part) => (loaded = part), (cause: unknown) => {
    loading = null;
    throw new PartLoadError("Page part unavailable", {cause});
  }));
  const Waiting = lazy(async () => ({default: await fetchPart()}));
  if (typeof window === "undefined") void fetchPart().catch(() => undefined);
  function Part(props: P) {
    // Chosen once, so a part that has its state never starts over when another copy finishes loading.
    const [Drawn] = useState<ComponentType<P>>(() => loaded ?? Waiting);
    return <PartBoundary><Suspense fallback={null}><Drawn {...props} /></Suspense></PartBoundary>;
  }
  return Object.assign(Part, {preload: async () => {await fetchPart();}});
}
