import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {CatchField} from "./CatchField";
import {CatchStack} from "./CatchStack";
import {CatchPageBody} from "./CatchPageBody";

const meta = {
  title: "Web UI/CatchField",
  component: CatchField,
  args: {recipe: "input", title: "Name"},
} satisfies Meta<typeof CatchField>;

export default meta;
type Story = StoryObj<typeof meta>;

const cities = ["Delhi", "Mumbai", "Bengaluru"];

const phoneCopy = {
  country: "Country code", search: "Search countries", noMatches: "No country matches", close: "Close",
  problems: {tooShort: "Too short for a mobile number in {country}", tooLong: "Too long for a mobile number in {country}",
    notMobile: "Not a mobile number in {country}"},
};

function PinGlyph() {
  return (
    <svg aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="1.8" viewBox="0 0 24 24">
      <path d="M12 21s7-6.2 7-11.5a7 7 0 1 0-14 0C5 14.8 12 21 12 21Z" />
      <circle cx="12" cy="9.5" r="2.5" />
    </svg>
  );
}

function Fields() {
  const [name, setName] = useState("");
  const [bio, setBio] = useState("Sunday runs along the Yamuna.");
  const [city, setCity] = useState<string | null>("Mumbai");
  const [reminders, setReminders] = useState(true);
  const [phone, setPhone] = useState("");
  return (
    <CatchStack gap={16}>
      <CatchField recipe="input" title="Name" inputHint="Your full name" value={name}
        onChanged={setName} />
      <CatchField recipe="input" title="Club" value="Fort Greene Run Club" />
      <CatchField recipe="input" title="Invite code" helperText="Invite code is available."
        helperTone="success" value="RUNCLUB" />
      <CatchField recipe="input" title="Email" errorText="Enter a valid email address"
        keyboardType="emailAddress" value="team@catch" />
      <CatchField recipe="input" title="Handle" inputMode="readOnly" value="@catch-hosts" />
      <CatchField recipe="input" title="Disabled email" inputMode="inactive"
        value="team@catch.events" />
      <CatchField recipe="input" title="Description" maxLines={4} maxLength={300} value={bio}
        onChanged={setBio} />
      <CatchField recipe="select" title="City" values={cities} itemLabelBuilder={(item) => item}
        value={city} onChanged={setCity} />
      <CatchField recipe="select" title="Neighbourhood" hintText="Choose a neighbourhood"
        values={cities} itemLabelBuilder={(item) => item} value={null} />
      <CatchField recipe="select" title="Home city" leading={<PinGlyph />} values={cities}
        itemLabelBuilder={(item) => item} value="Delhi" />
      <CatchField recipe="select" title="Closed city" inputMode="inactive" values={cities} itemLabelBuilder={(item) => item} value="Delhi" />
      <CatchField recipe="select" title="Event city" errorText="Choose a city" hintText="Choose a city" values={cities}
        itemLabelBuilder={(item) => item} value={null} />
      <CatchField recipe="input" title="Search" labelMode="hidden" inputHint="Search hosts"
        value="" />
      <CatchField recipe="input" title="Your mobile number" prefixText="+91" keyboardType="phone"
        autoComplete="tel-national" inputHint="98765 43210" helperText="Your pass and updates come by text." />
      <CatchField recipe="input" title="Longest run" suffixText="km" keyboardType="decimal" value="21.1" />
      <CatchField recipe="phone" title="Mobile number" copy={phoneCopy} countryCode="IN" inputHint="98765 43210"
        value={phone} onChanged={setPhone} />
      <CatchField recipe="phone" title="WhatsApp number" copy={phoneCopy} countryCode="IN" initialValue="+61 412 345 678" />
      <CatchField recipe="phone" title="Verified number" copy={phoneCopy} countryCode="IN" inputMode="readOnly"
        initialValue="+91 98765 43210" />
      <CatchField recipe="toggle" title="Show reminders" body="A note the evening before each plan"
        value={reminders} onChanged={setReminders} />
      <CatchField recipe="toggle" title="Locked setting" value onChanged={null} />
      <CatchField recipe="toggle" value={false} onChanged={() => {}}
        title="A much longer setting title that wraps onto a second line before it reaches the switch" />
    </CatchStack>
  );
}

/** catch.field on the web: input, multiline input, select, phone and toggle recipes. */
export const Contract: Story = {
  render: () => (
    <>
      <CatchPageBody constrainToContentWidth>
        <Fields />
      </CatchPageBody>
      <div data-catch-theme="dark" style={{background: "var(--catch-theme-bg)"}}>
        <CatchPageBody constrainToContentWidth>
          <Fields />
        </CatchPageBody>
      </div>
    </>
  ),
};
