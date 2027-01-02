import {createContext, useContext} from "react";

/**
 * True around a private link's page (a household's reply, a driver's trip)
 * drawn inside another page: the host page already has the one main landmark,
 * so the link page's body steps down to a plain block.
 */
export const EmbeddedLinkPageContext = createContext(false);

/** The element a link page's body is: main on its own address, a block when embedded. */
export function useLinkPageElement(): "main" | "div" {
  return useContext(EmbeddedLinkPageContext) ? "div" : "main";
}
