import type {Meta, StoryObj} from "@storybook/react-vite";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {CatchRoot} from "@catch/web-ui";
import {expect, userEvent, within} from "storybook/test";
import {askOutmoreCopy} from "@content/askOutmore";
import {askOutmorePanelCopy as copy} from "@content/askOutmorePanel";
import {provideAskOutmoreClient, type AskOutmoreClient} from "../features/askOutmore/controllers/useAskOutmoreController";
import {AskOutmoreBand} from "../features/askOutmore/ui/AskOutmoreBand";

/** The Function's answers, written here: a story never calls a model. */
const client: AskOutmoreClient = async ({question}) => /cost/u.test(question) ? {
  status: "answered", reason: null,
  answer: "Free events stay free. For paid events the fee is 5% of ticket sales, net of refunds, and never more than ₹10,000 a month. Your first 30 days from your first event are free.",
  sources: [{path: "/pricing/#fee", page: "Pricing", heading: "How the fee works"}, {path: "/pricing/#cap", page: "Pricing", heading: "Sell more, pay a smaller share."}],
} : {status: "handover", answer: null, sources: [], reason: "not_in_pages"};

const meta = {
  title: "Marketing Website/Ask",
  parameters: {
    layout: "fullscreen",
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
  },
  render: () => (
    <QueryClientProvider client={new QueryClient()}>
      <CatchRoot theme="day">{provideAskOutmoreClient(client, <AskOutmoreBand enabled path="/pricing/" />)}</CatchRoot>
    </QueryClientProvider>
  ),
} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

/** The band after a page's questions. */
export const Band: Story = {
  name: "Ask · band",
  parameters: {catchComponent: {id: "ask_outmore_band", routeIds: ["host", "pricing", "weddings"], states: ["band"]}},
};

async function open(canvasElement: HTMLElement) {
  await userEvent.click(within(canvasElement).getByRole("button", {name: askOutmoreCopy.band.button}));
  const page = within(canvasElement.ownerDocument.body);
  await page.findByRole("form", {name: askOutmoreCopy.band.sheet});
  return page;
}

/** Before the first question: what it is, how long questions are kept, and what people ask. */
export const Opened: Story = {
  name: "Ask · opened",
  parameters: {catchComponent: {id: "ask_outmore_band", routeIds: ["host", "pricing", "weddings"], states: ["opened"]}},
  play: async ({canvasElement}) => {
    await open(canvasElement);
  },
};

/** An answer with its pages, then a question no page answers. */
export const Conversation: Story = {
  name: "Ask · conversation",
  parameters: {catchComponent: {id: "ask_outmore_band", routeIds: ["host", "pricing", "weddings"], states: ["answered", "handover"]}},
  play: async ({canvasElement}) => {
    const page = await open(canvasElement);
    await userEvent.click(page.getByRole("button", {name: copy.suggestions.pricing[0]}));
    await page.findByText(/never more than/u);
    await userEvent.type(page.getByRole("textbox", {name: new RegExp(copy.panel.field, "u")}), "Do you rent out buzzers?");
    await userEvent.click(page.getByRole("button", {name: copy.panel.send}));
    await expect(await page.findByText(copy.handover.reasons.not_in_pages)).toBeVisible();
  },
};
