import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, within} from "storybook/test";
import {CatchChip} from "./CatchChip";
import {CatchControlField} from "./CatchControlField";
import {CatchDateField} from "./CatchDateField";
import {CatchDurationField} from "./CatchDurationField";
import {CatchMoneyField} from "./CatchMoneyField";
import {CatchMomentField} from "./CatchMomentField";
import {CatchNumberField} from "./CatchNumberField";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchTimeField} from "./CatchTimeField";

const rupee = {symbol: "₹", decimals: 2, lakhs: true};
const noop = () => undefined;
const meta = {title: "Web UI/CatchNumberField", component: CatchNumberField} satisfies Meta<typeof CatchNumberField>;
export default meta;
type Story = StoryObj;

/** The fields that hand over a value, not text: number, money, day, time, length, a moment for Admin. */
export const Contract: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchSurface block="plain" padding="lg">
        <CatchStack gap={16}>
          <CatchNumberField hint="40" label="Places" onChanged={noop} value={null} />
          <CatchNumberField decimals={1} label="Distance" onChanged={noop} unit="km" value={5.5} />
          <CatchNumberField error="Up to 50." label="Guests" onChanged={noop} value={60} />
          <CatchNumberField label="Locked" onChanged={null} value={12} />
          <CatchMoneyField amount={14800000} currency={rupee} help="What one guest pays." label="Price" onChanged={noop} />
          <CatchDateField label="Date" onChanged={noop} value="2027-01-31" />
          <CatchTimeField label="Starts" onChanged={noop} value="18:30" />
          <CatchDurationField label="Length" minutes={150} onChanged={noop} steps={[60, 90, 120, 180]} />
          <CatchControlField help="Pick any." label="Days" optional>
            {(labelId) => <CatchStack aria-labelledby={labelId} direction="row" gap={8} role="group">
              {["Sat", "Sun"].map((day) => <CatchChip key={day} label={day} onPressed={noop} selected={day === "Sun"} />)}
            </CatchStack>}
          </CatchControlField>
          <CatchMomentField label="Offer ends" onChanged={noop} value="2027-01-31T13:00:00.000Z" />
        </CatchStack>
      </CatchSurface>
    </CatchRoot>
  ),
};

function Price() {
  const [amount, setAmount] = useState<number | null>(null);
  return <CatchStack gap={8}><CatchMoneyField amount={amount} currency={rupee} label="Price" onChanged={setAmount} /><output>{amount}</output></CatchStack>;
}

/** Typed in a real browser: the digits group as they come, and a digit typed in the middle stays there. */
export const Interaction: Story = {
  render: () => <CatchRoot size="expanded" theme="day"><Price /></CatchRoot>,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const box = canvas.getByLabelText<HTMLInputElement>("Price");
    await userEvent.type(box, "148x000.50");
    await expect(box).toHaveValue("1,48,000.50");
    await expect(canvas.getByRole("status")).toHaveTextContent("14800050");
    await userEvent.type(box, "9", {initialSelectionStart: 1, initialSelectionEnd: 1});
    await expect(box).toHaveValue("19,48,000.50");
    await expect(box.selectionStart).toBe(2);
  },
};
