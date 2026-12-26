import {brand} from "@catch/brand";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, within} from "storybook/test";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchAccordion, type CatchAccordionItem} from "./CatchAccordion";
import {CatchLegacyText} from "./CatchLegacyText";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchAccordion",
  component: CatchAccordion,
  args: {items: []},
} satisfies Meta<typeof CatchAccordion>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["home", "host"];

const questions: CatchAccordionItem[] = [
  {answer: "No. You can browse and book on the website. The app adds reminders, your plans and check-in.", id: "app", question: "Do I need the app?"},
  {answer: "Yes. About a third of people come on their own, and hosts plan for it with a first hello and small groups.", id: "alone", question: "Can I come on my own?"},
  {answer: "Run clubs, supper clubs, quiz nights and other local organisers. Each page shows who hosts and what people say.", id: "hosts", question: "Who runs these events?"},
  {answer: "Browsing is free. Some events are free and some are ticketed; the price is on the event before you book.", id: "free", question: `Is ${brand.name} free?`},
  {answer: "Your name stays private until you're booked, and only the people at that event can see it.", id: "privacy", question: "Who can see what I share?"},
  {answer: "Pick your city and leave your number. We'll text you when the first events go live there.", id: "city", question: `What if ${brand.name} isn't in my city yet?`},
];

/** Closed, one open, several open at once (not exclusive), and on an ink band. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_accordion", routeIds: storyRoutes, states: ["closed", "open", "exclusive", "multiple", "on-ink"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Exclusive" as="section" block="band" padding="compact">
        <CatchAccordion defaultOpen={["alone"]} items={questions} name="faq-exclusive" />
      </CatchSurface>
      <CatchSurface aria-label="Several open" as="section" block="band" padding="compact">
        <CatchAccordion defaultOpen={["app", "free"]} exclusive={false} items={questions.slice(0, 4)} />
      </CatchSurface>
      <CatchSurface aria-label="On ink" as="section" block="band" color="ink" padding="compact">
        <CatchAccordion
          items={[{answer: <CatchLegacyText as="p" color="ink2" variant="bodyL">Answers can carry links and lists.</CatchLegacyText>, id: "rich", question: "Can an answer hold more than text?"}]}
          name="faq-ink"
        />
      </CatchSurface>
    </StoryPage>
  ),
  play: async ({canvasElement}) => {
    const band = within(within(canvasElement).getByRole("region", {name: "Exclusive"}));
    const free = band.getByText(`Is ${brand.name} free?`).closest("details")!;
    const alone = band.getByText("Can I come on my own?").closest("details")!;
    await expect(alone).toHaveAttribute("open");
    await userEvent.click(band.getByText(`Is ${brand.name} free?`));
    await expect(free).toHaveAttribute("open");
    await expect(alone).not.toHaveAttribute("open");
  },
};

/** The homepage's questions. */
export const Reference: Story = {
  parameters: {catchComponent: {id: "shared_accordion", routeIds: storyRoutes, states: ["board-reference"]}},
  render: () => (
    <ReferenceComparison
      desktop={{capture: "home/mumbai_live/1280", height: 480, width: 548, x: 668, y: 5930}}
      label="FAQ"
      phone={{capture: "home/mumbai_live/390", height: 446, width: 358, x: 16, y: 7920}}
      render={() => <CatchAccordion items={questions} name="faq-reference" />}
    />
  ),
};

const faq = [
  {title: "Do I need the app?", body: "You can browse and book on the web. The app keeps your plans, reminders, group chats and the hosts you follow in one place."},
  {title: "Can I come on my own?", body: "Yes. Lots of people do. Hosts plan a group, a game or a first hello so it’s easy to start talking."},
  {title: `Is ${brand.name} free?`, body: "Browsing and the app are free. Hosts set the price of each plan, many are free, and you see the full price before you book."},
];

/** catch.accordion: the system Accordion at md and lg, several open at once, and the Website v2 list it keeps for its callers. */
export const Contract: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchSurface block="plain" padding="lg">
        <CatchStack gap={32} style={{maxWidth: 640}}>
          <CatchStack gap={8}><CatchText tone="secondary" variant="label-kicker">system-sm</CatchText><CatchAccordion items={faq} name="contract-sm" size="sm" /></CatchStack>
          <CatchStack gap={8}><CatchText tone="secondary" variant="label-kicker">system-md</CatchText><CatchAccordion items={faq} name="contract-md" size="md" /></CatchStack>
          <CatchStack gap={8}><CatchText tone="secondary" variant="label-kicker">system-lg</CatchText><CatchAccordion defaultOpen={[0]} items={faq} name="contract-lg" size="lg" /></CatchStack>
          <CatchStack gap={8}><CatchText tone="secondary" variant="label-kicker">multiple</CatchText><CatchAccordion defaultOpen={[0, 1]} items={faq} multiple size="md" /></CatchStack>
          <CatchStack gap={8}><CatchText tone="secondary" variant="label-kicker">website</CatchText><CatchAccordion items={faq.map((item, index) => ({id: String(index), question: item.title, answer: item.body}))} name="contract-website" /></CatchStack>
        </CatchStack>
      </CatchSurface>
    </CatchRoot>
  ),
};
