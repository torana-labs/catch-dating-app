import {createContext, createElement, useContext, useState, type ReactNode} from "react";
import {createHostStartClient, type HostStartClient} from "../api/hostStartClient";

const hostStartClientContext = createContext<HostStartClient | null>(null);

/**
 * Gives the sign-up and the new-event forms inside `children` this client.
 *
 * @internal stories and tests answer the commands themselves
 */
export function provideHostStartClient(client: HostStartClient, children: ReactNode): ReactNode {
  return createElement(hostStartClientContext.Provider, {value: client}, children);
}

/** The provided client, else the site's, made once for the component so its request keys last. */
export function useHostStartClient(): HostStartClient {
  const provided = useContext(hostStartClientContext);
  const [site] = useState(() => provided ?? createHostStartClient());
  return provided ?? site;
}
