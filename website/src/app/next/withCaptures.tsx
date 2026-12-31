import type {ComponentType} from "react";
import type {CaptureSlots} from "../../shared/media/captureSlot";

/**
 * A page that shows app captures, given their manifest, so only those pages
 * load it. The page's own import() stays in its dynamic() call: Next reads it
 * there to send the page's stylesheets and code with the HTML.
 */
export async function withCaptures<P extends {captures?: CaptureSlots}>(load: Promise<ComponentType<P>>) {
  const [Page, {marketingCaptures}] = await Promise.all([load, import("../marketingCaptures")]);
  return function PageWithCaptures(props: Omit<P, "captures">) {return <Page {...props as P} captures={marketingCaptures} />;};
}
