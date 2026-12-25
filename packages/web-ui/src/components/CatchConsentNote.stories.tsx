import {brand} from "@catch/brand";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchConsentNote} from "./CatchConsentNote";
import {CatchStack} from "./CatchStack";

const meta = {
  title: "Web UI/CatchConsentNote",
  component: CatchConsentNote,
  args: {href: "/privacy/", linkLabel: "Privacy", text: `From ${brand.name}. Stop any time.`},
} satisfies Meta<typeof CatchConsentNote>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["home", "city_format", "playbook_guide"];

/** The short lines under the website's WhatsApp forms, on white, on paper and as a long line that wraps with the link. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_consent_note", routeIds: storyRoutes, states: ["white", "paper", "long-line"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="On white" as="section" block="band" padding="compact">
        <CatchStack gap={8}>
          <CatchConsentNote href="/privacy/" linkLabel="Privacy" text={`One WhatsApp message from ${brand.name} when the app launches.`} />
          <CatchConsentNote href="/privacy/" linkLabel="Privacy" text={`${brand.name} will reply on WhatsApp.`} />
        </CatchStack>
      </CatchSurface>
      <CatchSurface aria-label="On paper" as="section" block="band" color="tile" padding="compact">
        <CatchConsentNote href="/privacy/" linkLabel="Privacy" text={`From ${brand.name}. Stop any time.`} />
      </CatchSurface>
      <CatchSurface aria-label="Long line" as="section" block="band" padding="compact">
        <CatchConsentNote href="/privacy/" linkLabel="Privacy"
          text="Tapping Notify me means you agree to get new plans in Mumbai on WhatsApp, about once a week. You can stop any time." />
      </CatchSurface>
    </StoryPage>
  ),
};
