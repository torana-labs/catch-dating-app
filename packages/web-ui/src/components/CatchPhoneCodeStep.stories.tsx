import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, within} from "storybook/test";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchPhoneCodeStep, type CatchPhoneCodeStepProps} from "./CatchPhoneCodeStep";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";

const noop = () => undefined;
const args = {
  step: "code", phone: "+91 98765 43210", code: "", countryCode: "IN", pending: false, resendIn: 28, recaptchaId: "story-recaptcha",
  copy: {phone: "Phone number", phoneHint: "98765 43210", send: "Text me a code", code: "Six-digit code", verify: "Sign in",
    sentTo: "Phone", changeNumber: "Change", changeNumberLabel: "Change phone number", resend: "Resend code",
    resendIn: "Didn’t get it? Resend in {time}"},
  fieldCopy: {country: "Country code", search: "Search countries", noMatches: "No country matches", close: "Close",
    problems: {tooShort: "That's too short for a mobile number in {country}.", tooLong: "That's too long for a mobile number in {country}.",
      notMobile: "That isn't a mobile number in {country}."}},
  onPhoneChanged: noop, onCodeChanged: noop, onSend: noop, onVerify: noop, onResend: noop, onChangeNumber: noop,
} satisfies CatchPhoneCodeStepProps;

const meta = {title: "Web UI/CatchPhoneCodeStep", component: CatchPhoneCodeStep, args} satisfies Meta<typeof CatchPhoneCodeStep>;
export default meta;
type Story = StoryObj<typeof meta>;

/** Both halves: the number, the code with the resend wait, resend offered, and a refused code. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_phone_code_step", routeIds: ["account", "event_detail_canonical"], states: ["phone", "code", "resend", "error"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Phone and code" as="section" block="band" padding="compact">
        <CatchStack gap={48}>
          <CatchPhoneCodeStep {...args} phone="" recaptchaId="story-phone" step="phone" />
          <CatchPhoneCodeStep {...args} code="482" recaptchaId="story-code" />
          <CatchPhoneCodeStep {...args} recaptchaId="story-resend" resendIn={0} />
          <CatchPhoneCodeStep {...args} code="482913" error="That code is incorrect. Try again." recaptchaId="story-error" resendIn={0} />
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
};

function Refused() {
  const [code, setCode] = useState("482913");
  return <CatchPhoneCodeStep {...args} code={code} error="That code is incorrect. Try again." onCodeChanged={setCode} />;
}

/** A refused code is selected, so the next digit typed starts it again and clears the error. */
export const Retry: Story = {
  render: () => <StoryPage><CatchSurface aria-label="Retry" as="section" block="band" padding="compact"><Refused /></CatchSurface></StoryPage>,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("textbox", {name: "Six-digit code"})).toHaveFocus();
    await userEvent.keyboard("730164");
    await expect(canvas.getByRole("textbox", {name: "Six-digit code"})).toHaveValue("730164");
    await expect(canvas.queryByText("That code is incorrect. Try again.")).toBeNull();
  },
};
