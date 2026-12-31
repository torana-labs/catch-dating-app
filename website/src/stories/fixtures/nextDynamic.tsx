import {useEffect, useState, type ComponentType} from "react";

/*
 * next/dynamic for Storybook and the unit tests (vite.config.ts): Next's own
 * needs its bundler and server. A part loads once it is drawn, and shows
 * nothing until then. A test that draws a page and reads a part at once calls
 * loadDynamicParts first.
 */
const parts = new Set<() => Promise<unknown>>();

export default function dynamic<P extends object>(load: () => Promise<ComponentType<P>>): ComponentType<P> {
  let loaded: ComponentType<P> | null = null;
  let loading: Promise<ComponentType<P>> | null = null;
  const fetchPart = () => (loading ??= load().then((part) => (loaded = part)));
  parts.add(fetchPart);
  return function DynamicPart(props: P) {
    const [Part, setPart] = useState<ComponentType<P> | null>(() => loaded);
    useEffect(() => {
      if (!Part) void fetchPart().then((part) => setPart(() => part));
    }, [Part]);
    return Part ? <Part {...props} /> : null;
  };
}

/** Loads every dynamic part of the modules a test has imported. */
export async function loadDynamicParts(): Promise<void> {
  await Promise.all([...parts].map((part) => part()));
}
