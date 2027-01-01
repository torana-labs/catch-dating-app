import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, waitFor, within} from "storybook/test";
import {CatchConsentBanner} from "./CatchConsentBanner";

/** Short screens where the banner must keep Allow and Reject on screen together. 200% zoom halves the CSS viewport. */
const fitViewports = {
  consent375Tall: {name: "Consent · 375×812", styles: {width: "375px", height: "812px"}, type: "mobile"},
  consent320: {name: "Consent · 320×568", styles: {width: "320px", height: "568px"}, type: "mobile"},
  consent375: {name: "Consent · 375×667", styles: {width: "375px", height: "667px"}, type: "mobile"},
  consentLandscape: {name: "Consent · landscape 568×320", styles: {width: "568px", height: "320px"}, type: "mobile"},
  consent320Zoom: {name: "Consent · 320×568 at 200%", styles: {width: "160px", height: "284px"}, type: "mobile"},
  consentLandscapeZoom: {name: "Consent · landscape 667×375 at 200%", styles: {width: "334px", height: "188px"}, type: "mobile"},
} as const;

const meta = {
  title: "Web UI/CatchConsentBanner",
  component: CatchConsentBanner,
  parameters: {viewport: {options: fitViewports}},
  args: {
    allow: {label: "Allow analytics and marketing", shortLabel: "Allow", onPressed: () => undefined},
    reject: {label: "Reject", onPressed: () => undefined},
    customize: {
      label: "Customize",
      title: "Choose cookies",
      essential: "Essential cookies keep the site working and remember this choice. They are always on.",
      categories: [
        // The website's own lengths, so the stories measure what visitors see.
        {id: "analytics", label: "Site analytics",
          description: "Analytics tags record the pages you visit, what you click and your booking steps."},
        {id: "marketing", label: "Marketing measurement",
          description: "Ad tags record the ad that brought you and the bookings and inquiries that follow. Includes site analytics.",
          includes: "analytics"},
      ],
      selected: [],
      saveLabel: "Save choices",
      backLabel: "Back",
      onSave: () => undefined,
    },
    details: "Choose essential only, site analytics, or analytics and marketing measurement. You can change or withdraw your choice at any time from the footer.",
    detailsLabel: "Details",
    label: "Cookie choices",
    shortSummary: "Allow cookies to measure this site and our ads?",
    summary: "Allow cookies so we can see what’s working on this site and which of our ads bring people here.",
  },
} satisfies Meta<typeof CatchConsentBanner>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["home", "host"];

/** The banner at the corner on wide pages; at phone size it docks to the bottom edge. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_marketing_consent_banner_shell", routeIds: storyRoutes, states: ["corner-card", "phone-sheet"]}},
  render: (args) => <CatchConsentBanner {...args} />,
};

/** Each named button lies wholly inside both the screen and the banner's visible box, all at once. */
async function expectOnScreen(banner: HTMLElement, names: readonly string[]) {
  await waitFor(() => {
    const box = banner.getBoundingClientRect();
    const top = Math.max(0, box.top) - 0.5, bottom = Math.min(window.innerHeight, box.bottom) + 0.5;
    for (const name of names) {
      const rect = within(banner).getByRole("button", {name}).getBoundingClientRect();
      expect({name, shown: rect.top >= top && rect.bottom <= bottom}).toEqual({name, shown: true});
    }
  });
}

/** Allow, Reject and Customize side by side, Allow and Reject the same size, and most of the screen left to the page. */
async function expectOneRow(banner: HTMLElement) {
  const [allow, reject, customize] = ["Allow", "Reject", "Customize"].map((name) => within(banner).getByRole("button", {name}).getBoundingClientRect());
  await expect([reject.top, customize.top]).toEqual([allow.top, allow.top]);
  await expect(Math.abs(allow.width - reject.width)).toBeLessThan(1);
  await expect(allow.height).toBe(reject.height);
  await expect(banner.offsetHeight).toBeLessThanOrEqual(120);
  // The row has room to spare: it holds while a wider fallback font shows.
  const buttons = ["Allow", "Reject", "Customize"].map((name) => within(banner).getByRole("button", {name}));
  for (const button of buttons) button.style.letterSpacing = "1px";
  await expect(new Set(buttons.map((button) => button.getBoundingClientRect().top)).size).toBe(1);
  for (const button of buttons) button.style.letterSpacing = "";
}

/** When the text above the buttons scrolls, it says so: its lower edge fades and a hairline sits over the buttons. */
async function expectScrollShown(banner: HTMLElement) {
  const text = banner.firstElementChild as HTMLElement;
  text.scrollTop = 0;
  await waitFor(() => expect(text.scrollHeight > text.clientHeight + 1 ? text.hasAttribute("data-more") : true).toBe(true));
}

/** Customize shows every option whole, box, label and description, with nothing to scroll and no fade. */
async function expectOptionsWhole(banner: HTMLElement) {
  const text = banner.firstElementChild as HTMLElement;
  // Customize was asked for, so on a phone it may take most of the screen, not the first layer's share.
  await expect(Number.parseFloat(getComputedStyle(banner).maxBlockSize)).toBeGreaterThanOrEqual(Math.floor(0.85 * window.innerHeight));
  await waitFor(() => {
    expect(text.scrollHeight).toBeLessThanOrEqual(text.clientHeight + 1);
    expect(text.hasAttribute("data-more")).toBe(false);
    const area = text.getBoundingClientRect();
    for (const box of within(banner).getAllByRole("checkbox")) {
      const option = (box.closest("label") ?? box).getBoundingClientRect();
      expect({option: box.getAttribute("aria-describedby") ?? box.id, whole: option.top >= area.top - 0.5 && option.bottom <= area.bottom + 0.5})
        .toEqual({option: box.getAttribute("aria-describedby") ?? box.id, whole: true});
    }
  });
}

const fit = (viewport: keyof typeof fitViewports, optionsWhole = false): Story => ({
  globals: {viewport: {value: viewport, isRotated: false}},
  render: (args) => <CatchConsentBanner {...args} />,
  play: async ({canvasElement}) => {
    const banner = await within(canvasElement.ownerDocument.body).findByRole("complementary", {name: "Cookie choices"});
    // The viewport really is the short screen under test.
    await expect(window.innerWidth).toBe(Number.parseInt(fitViewports[viewport].styles.width, 10));
    await expectOnScreen(banner, ["Allow", "Reject"]);
    if (optionsWhole) await expectOneRow(banner);
    await expectScrollShown(banner);
    await userEvent.click(within(banner).getByRole("button", {name: "Customize"}));
    await userEvent.click(within(banner).getByRole("checkbox", {name: /Marketing measurement/u}));
    await expectOnScreen(banner, ["Save choices", "Back"]);
    if (optionsWhole) await expectOptionsWhole(banner);
    await expectScrollShown(banner);
    // The full statement is under Customize here, and never pushes Save and Back off the screen.
    await userEvent.click(within(banner).getByText("Details"));
    await expectOnScreen(banner, ["Save choices", "Back"]);
    await expectScrollShown(banner);
  },
});

/**
 * Allow and Reject stay on screen together, and Save and Back stay reachable with Details open too.
 * On a phone held upright the choices share one row, and the banner leaves the page in view.
 * At normal text on a phone held upright, Customize also grows to show both options whole.
 */
export const Fits375x812: Story = fit("consent375Tall", true);
export const Fits320x568: Story = fit("consent320", true);
export const Fits375x667: Story = fit("consent375", true);
export const FitsLandscape568x320: Story = fit("consentLandscape");
export const Fits320x568At200: Story = fit("consent320Zoom");
export const FitsLandscape667x375At200: Story = fit("consentLandscapeZoom");
