import {createContext, useContext, type ReactNode} from "react";

const EmbeddedLinkPageContext = createContext(false);

/**
 * Draws a private link's page (a household's reply, a driver's trip) inside
 * another page: the host page already has the one main landmark, so the link
 * page's body steps down to a plain block.
 */
export function EmbeddedLinkPage({children}: {children: ReactNode}) {
  return <EmbeddedLinkPageContext.Provider value={true}>{children}</EmbeddedLinkPageContext.Provider>;
}

/** The element a link page's body is: main on its own address, a block when embedded. */
export function useLinkPageElement(): "main" | "div" {
  return useContext(EmbeddedLinkPageContext) ? "div" : "main";
}
