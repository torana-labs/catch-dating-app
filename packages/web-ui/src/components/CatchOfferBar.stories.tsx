import type {Meta, StoryObj} from "@storybook/react-vite";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchOfferBar, CatchOfferBarChoice} from "./CatchOfferBar";

const noop = () => undefined;
const args = {
  label: "Founding host places",
  lead: <>Founding hosts in <CatchOfferBarChoice label="change city" onPressed={noop} open={false} value="Mumbai" /></>,
  children: "get 90 days without fees instead of 30.",
  note: "38 of 50 places left",
  action: {href: "#start", label: "Claim a place"},
};

const meta = {title: "Web UI/CatchOfferBar", component: CatchOfferBar, args} satisfies Meta<typeof CatchOfferBar>;
export default meta;
type Story = StoryObj<typeof meta>;

/** The offer with a word to change and a link, and the bare sentence on the page where the offer is taken up. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_offer_bar", routeIds: ["host", "pricing"], states: ["with-link", "without-link"]}},
  render: () => (
    <StoryPage>
      <CatchOfferBar {...args} />
      <CatchOfferBar label="Offer without a link" lead="Founding hosts in Mumbai" note={args.note}>{args.children}</CatchOfferBar>
    </StoryPage>
  ),
};

/** The word the reader can change, closed and with its list open. */
export const CityChoice: Story = {
  parameters: {catchComponent: {id: "shared_offer_bar_choice", routeIds: ["host", "pricing"], states: ["closed", "open"]}},
  render: () => (
    <StoryPage>
      <CatchOfferBar {...args} />
      <CatchOfferBar {...args} label="Founding host places, city list open"
        lead={<>Founding hosts in <CatchOfferBarChoice label="change city" onPressed={noop} open value="Mumbai" /></>} />
    </StoryPage>
  ),
};
