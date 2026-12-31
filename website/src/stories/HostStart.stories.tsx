import type {Meta, StoryObj} from "@storybook/react-vite";
import {applyBrand} from "@content/brand";
import start from "@content/playbook/pages/host/start.json";
import {validatedPlaybookPage} from "@content/playbook/playbookContract";
import {marketingCaptures} from "../app/marketingCaptures";
import {FoundingPlacesProvider} from "../features/marketing/controllers/useFoundingPlaces";
import {PlaybookPage} from "../features/playbook/ui/PlaybookPage";
import {foundingPlacesFixture} from "./fixtures/foundingPlaces";

// The page lays out by the window's width, so each width is a viewport rather than a frame.
const viewports = {
  startDesktop: {name: "Trial page · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
  startPhone: {name: "Trial page · phone 390", styles: {width: "390px", height: "844px"}, type: "mobile"},
} as const;
const at1280 = {globals: {viewport: {value: "startDesktop", isRotated: false}}};
const at390 = {globals: {viewport: {value: "startPhone", isRotated: false}}};

const meta = {
  title: "Marketing Website/Host start",
  parameters: {
    layout: "fullscreen",
    viewport: {options: viewports},
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
  },
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

const page = applyBrand(validatedPlaybookPage(start));
const Start = () => <PlaybookPage captures={marketingCaptures} page={page} />;

/** On a phone while places are open: the free days, then the store badges and the link. */
export const Start390: Story = {
  ...at390,
  name: "/host/start/ · 390",
  parameters: {catchComponent: {id: "host_trial_start", routeIds: ["host_start"], states: ["founding"]}},
  render: () => <FoundingPlacesProvider value={foundingPlacesFixture}><Start /></FoundingPlacesProvider>,
};

/** On a laptop with no place left anywhere: the standard trial and the QR code. */
export const Start1280: Story = {
  ...at1280,
  name: "/host/start/ · no places · 1280",
  parameters: {catchComponent: {id: "host_trial_start", routeIds: ["host_start"], states: ["standard"]}},
  render: () => <Start />,
};
