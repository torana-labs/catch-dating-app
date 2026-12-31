import {expect, userEvent, waitFor, within} from "storybook/test";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchRoot} from "@catch/web-ui";
import {applyBrand} from "@content/brand";
import {foundingPlacesCopy} from "@content/foundingPlaces";
import pricing from "@content/playbook/pages/product/pricing.json";
import safety from "@content/playbook/pages/resources/safety.json";
import runClubs from "@content/playbook/pages/host/run-clubs.json";
import start from "@content/playbook/pages/host/start.json";
import {validatedPlaybookPage} from "@content/playbook/playbookContract";
import {marketingCaptures} from "../app/marketingCaptures";
import {HostPage} from "../features/host/ui/HostPage";
import {FoundingPlacesProvider} from "../features/marketing/controllers/useFoundingPlaces";
import {FoundingPlacesBand} from "../features/marketing/ui/FoundingPlacesBand";
import {FoundingPlacesStrip} from "../features/marketing/ui/FoundingPlacesStrip";
import {PlaybookPage} from "../features/playbook/ui/PlaybookPage";
import {foundingPlacesFixture} from "./fixtures/foundingPlaces";

// The strip and the header lay out by the window's width, so each width is a viewport rather than a frame.
const viewports = {
  foundingDesktop: {name: "Founding places · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
  foundingPhone: {name: "Founding places · phone 390", styles: {width: "390px", height: "844px"}, type: "mobile"},
} as const;
const at1280 = {globals: {viewport: {value: "foundingDesktop", isRotated: false}}};
const at390 = {globals: {viewport: {value: "foundingPhone", isRotated: false}}};

const meta = {
  title: "Marketing Website/Founding places",
  parameters: {
    layout: "fullscreen",
    viewport: {options: viewports},
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
  },
  decorators: [(Story) => <FoundingPlacesProvider value={foundingPlacesFixture}><Story /></FoundingPlacesProvider>],
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

const host = () => <HostPage captures={marketingCaptures} />;
const startPage = applyBrand(validatedPlaybookPage(start));
const safetyPage = applyBrand(validatedPlaybookPage(safety));
const runClubsPage = applyBrand(validatedPlaybookPage(runClubs));
const pricingPage = applyBrand(validatedPlaybookPage(pricing));

/** The host page while places are open: the strip above the header names the visitor's city. */
export const HostPage1280: Story = {...at1280, name: "Host page · 1280", render: host};
export const HostPage390: Story = {...at390, name: "Host page · 390", render: host};
/** The trial page: its strip has no "Claim a place", because this is where a place is claimed. */
export const StartPage1280: Story = {...at1280, name: "Trial page · 1280", render: () => <PlaybookPage captures={marketingCaptures} page={startPage} />};
export const StartPage390: Story = {...at390, name: "Trial page · 390", render: () => <PlaybookPage captures={marketingCaptures} page={startPage} />};
/** The pricing page, with every city's places above the free trial. */
export const PricingPage1280: Story = {...at1280, name: "Pricing · 1280", render: () => <PlaybookPage captures={marketingCaptures} page={pricingPage} />};

/** Every city's places, one of them full, as /pricing/ draws them. */
export const CityTable390: Story = {
  ...at390,
  name: "City table · 390",
  parameters: {catchComponent: {id: "founding_places_band", routeIds: ["pricing"], states: ["open", "full"]}},
  render: () => <CatchRoot theme="day"><FoundingPlacesBand id="founding-places" kicker="Founding hosts" title="Founding places, city by city." /></CatchRoot>,
};

/** Another city picked from the strip, down to its last place. */
export const LastPlace: Story = {
  ...at390,
  name: "Strip · last place",
  parameters: {catchComponent: {id: "founding_places_strip", routeIds: ["host", "pricing"], states: ["open", "last-place", "city-menu"]}},
  render: () => <CatchRoot theme="day"><FoundingPlacesStrip href="/host/start/" page="host" /></CatchRoot>,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: `Mumbai, ${foundingPlacesCopy.strip.change}`}));
    await expect(canvas.getByRole("option", {name: /Goa/u})).toBeDisabled();
    await userEvent.click(canvas.getByRole("option", {name: /Pune/u}));
    await expect(canvas.getByText("1 of 25 places left")).toBeVisible();
    window.localStorage.removeItem("catch_city_choice_v1");
  },
};

/**
 * The phone bar, and a check that it shows, or doesn't, once the page has scrolled. The bar is for phones: from 600px
 * (CatchSiteDock) it never shows. The saved pictures draw these stories at both widths, so both are checked.
 */
function phoneBar(canvasElement: HTMLElement) {
  const bar = canvasElement.querySelector<HTMLElement>("[role=group][aria-label='Quick actions']")!;
  const phone = window.innerWidth < 600;
  const scrollTo = async (section: string, shows: boolean) => {
    canvasElement.querySelector(section)!.scrollIntoView();
    await waitFor(() => (shows && phone ? expect(bar).toBeVisible() : expect(bar).not.toBeVisible()));
  };
  return {bar, phone, scrollTo};
}

/** The phone bar halfway down a long page: the visitor's city's free days, once the page's own buttons have scrolled away. */
export const PhoneBar390: Story = {
  ...at390,
  name: "Phone bar · 390",
  parameters: {catchComponent: {id: "playbook_phone_bar", routeIds: ["host_run_clubs"], states: ["founding-days"]}},
  render: () => <PlaybookPage captures={marketingCaptures} page={runClubsPage} />,
  play: async ({canvasElement}) => {
    const {bar, phone, scrollTo} = phoneBar(canvasElement);
    // The page opens on its own button, so the bar waits; it leaves again beside the page's last one.
    await expect(bar).not.toBeVisible();
    await scrollTo("#start", false);
    await scrollTo("#checklist", true);
    if (phone) await expect(within(bar).getByRole("link", {name: "Start free for 90 days"})).toBeInTheDocument();
  },
};

/** A guest page's phone bar: See plans and WhatsApp, once the page's own button to the plans has scrolled away. */
export const GuestPhoneBar390: Story = {
  ...at390,
  name: "Guest phone bar · 390",
  parameters: {catchComponent: {id: "guest_phone_bar", routeIds: ["safety", "not_found"], states: ["guest"]}},
  render: () => <PlaybookPage captures={marketingCaptures} page={safetyPage} />,
  play: async ({canvasElement}) => {
    const {bar, phone, scrollTo} = phoneBar(canvasElement);
    await expect(bar).not.toBeVisible();
    await scrollTo("#conduct", true);
    if (phone) await expect(within(bar).getByRole("link", {name: "See plans"})).toHaveAttribute("href", "/explore/");
  },
};
