import type {Meta, StoryObj} from "@storybook/react-vite";
import {useEffect, type ReactNode} from "react";
import {MemoryRouter} from "react-router";
import {hostBillingCopy} from "../content/hostBilling";
import {HostBillingView} from "../features/hostBilling/ui/HostBillingPage";
import {hostBilling} from "./fixtures/hostBilling";

// The owner's bills as the reports page shows them, in iPhone Safari
// (tool/marketing/capture_manifest.json, host-web-bill). The page and its
// synthetic bills are the ones the Host Billing stories show.
const meta = {
  title: "Marketing Website/Web captures/Host bill",
  parameters: {layout: "fullscreen"},
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

/** Scrolls to the bills, which sit under the trial and the plan on a phone, once the fonts have set the heights above. */
function ScrolledToBills({children}: {children: ReactNode}) {
  useEffect(() => {
    void document.fonts.ready.then(() => {
      const bills = [...document.querySelectorAll("h2, h3")]
        .find((heading) => heading.textContent?.includes(hostBillingCopy.bills.title));
      if (bills) window.scrollTo(0, bills.getBoundingClientRect().top + window.scrollY - 10);
    });
  }, []);
  return children;
}

/** /host/billing/ after the trial: a bill to pay, a free month, and what the messages cost. */
export const Bills: Story = {
  render: () => (
    <MemoryRouter initialEntries={["/host/billing/"]}>
      <ScrolledToBills><HostBillingView {...hostBilling} /></ScrolledToBills>
    </MemoryRouter>
  ),
};
