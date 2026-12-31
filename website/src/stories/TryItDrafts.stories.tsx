import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, within} from "storybook/test";
import {tryItComeBackCopy, tryItDraftsPageCopy as copy} from "@content/tryItDrafts";
import {CatchGroundCard, CatchRoot} from "@catch/web-ui";
import {provideTryItDraftsClient, type DraftsPageController} from "../features/tryIt/controllers/useTryItDrafts";
import {DraftsView} from "../features/tryIt/ui/DraftsPage";
import {TryItComeBack} from "../features/tryIt/ui/TryItFrame";
import {fixtureCaller} from "./fixtures/tryItCommands";
import {fixtureDrafts, scriptedDraftsClient} from "./fixtures/tryItDrafts";

// Your drafts (/host/drafts/) and the offer to come back at the end of a
// try-it tool: drawn from the system (no board) and reviewed at the phone's
// 390 and a desktop's 1280. Every name is fictional.
const noop = () => undefined;
const drafts: DraftsPageController = {phase: "ready", drafts: fixtureDrafts, phone: fixtureCaller.phoneNumber, keep: noop, keeping: "idle",
  remember: noop, refresh: noop};
const viewports = {
  draftsPhone: {name: "Your drafts · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  draftsDesktop: {name: "Your drafts · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;
const desktop = {globals: {viewport: {value: "draftsDesktop", isRotated: false}}};
const states = ["signed-out", "phone-needed", "loading", "drafts", "kept", "empty", "failed"];

const meta = {
  title: "Marketing Website/Try-it tools/Your drafts",
  component: DraftsView,
  parameters: {viewport: {options: viewports}},
  globals: {viewport: {value: "draftsPhone", isRotated: false}},
  args: drafts,
} satisfies Meta<typeof DraftsView>;
export default meta;
type Story = StoryObj<typeof meta>;

export const Drafts: Story = {
  parameters: {catchRoute: {id: "host_drafts", path: "/host/drafts/", reviewStates: states, stateCoverage: {storybook: states, manual: []}}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: copy.title})).toBeVisible();
    await expect(canvas.getByRole("button", {name: copy.keep.action})).toBeEnabled();
  },
};
export const DraftsDesktop: Story = {...desktop};
export const DraftsKeptLonger: Story = {args: {keeping: "done"}};
export const Kept: Story = {args: {drafts: {...fixtureDrafts, deletesAt: null}, keep: null}};
export const SignedOut: Story = {args: {phase: "signedOut", drafts: null, phone: null}};
export const SignedOutDesktop: Story = {...desktop, args: SignedOut.args};
export const PhoneNeeded: Story = {args: {phase: "phoneNeeded", drafts: null, phone: null}};
export const Loading: Story = {args: {phase: "loading", drafts: null}};
export const Empty: Story = {args: {phase: "empty", drafts: null}};
export const Failed: Story = {args: {phase: "failed", drafts: null}};

const comeBack = (client: ReturnType<typeof scriptedDraftsClient>) => () => (
  <CatchRoot theme="day"><CatchGroundCard ground="white" outlined>{provideTryItDraftsClient(client, <TryItComeBack caller={fixtureCaller} />)}</CatchGroundCard></CatchRoot>
);
const messageOn = {...fixtureDrafts, whatsapp: {link: true, reminder: true}};
/** While our own WhatsApp message is off: the visitor sends the link to themselves. */
export const ComeBack: Story = {render: comeBack(scriptedDraftsClient())};
/** Once the owner turns our message and the reminder on. */
export const ComeBackSent: Story = {
  render: comeBack(scriptedDraftsClient(messageOn)),
  play: async ({canvasElement}) => {
    await userEvent.click(await within(canvasElement).findByRole("button", {name: tryItComeBackCopy.send}));
    await expect(await within(canvasElement).findByText(tryItComeBackCopy.reminder)).toBeVisible();
  },
};
