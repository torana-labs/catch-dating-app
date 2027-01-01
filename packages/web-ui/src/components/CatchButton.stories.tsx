import {brand} from "@catch/brand";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, within} from "storybook/test";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchButton, type CatchButtonSize, type CatchButtonVariant} from "./CatchButton";
import {CatchIndexRow} from "./CatchIndexRow";
import {CatchNotice} from "./CatchNotice";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchTable} from "./CatchTable";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchButton",
  component: CatchButton,
  args: {label: "Book", onPressed: () => undefined},
} satisfies Meta<typeof CatchButton>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

function Share() {
  return (
    <svg aria-hidden="true" fill="none" stroke="currentColor" strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} viewBox="0 0 24 24">
      <path d="M12 3v12M7 8l5-5 5 5M5 14v6h14v-6" />
    </svg>
  );
}

function Pin() {
  return (
    <svg aria-hidden="true" fill="none" stroke="currentColor" strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} viewBox="0 0 24 24">
      <path d="M12 21s7-6.2 7-12a7 7 0 0 0-14 0c0 5.8 7 12 7 12zM12 11.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5" />
    </svg>
  );
}

function Outward() {
  return (
    <svg aria-hidden="true" fill="none" stroke="currentColor" strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} viewBox="0 0 24 24">
      <path d="M7 17 17 7M9 7h8v8" />
    </svg>
  );
}

const variants: CatchButtonVariant[] = ["primary", "secondary", "quiet", "danger", "light"];
const sizes: CatchButtonSize[] = ["sm", "md", "lg"];

function Matrix() {
  return (
    <CatchStack gap={28}>
      {sizes.map((size) => (
        <CatchStack direction="row" key={size} gap={12} wrap>
          {variants.map((variant) => <CatchButton key={variant} label={`${variant} ${size}`} onPressed={noop} size={size} variant={variant} />)}
        </CatchStack>
      ))}
      <CatchStack direction="row" gap={12} wrap>
        <CatchButton label="Share" leading={<Share />} onPressed={noop} variant="secondary" />
        <CatchButton href="#luma" label="Tickets" onPressed={noop} trailing={<Outward />} variant="secondary" />
        <CatchButton accentColor="var(--catch-palette-coral-deep)" label="Book" onPressed={noop} />
        <CatchButton label="Book" onPressed={null} />
        <CatchButton label="Remind me" onPressed={null} variant="secondary" />
        <CatchButton label="Booking" onPressed={noop} status="loading" />
        <CatchButton isInteractive={false} label="Booked" onPressed={noop} variant="secondary" />
        <CatchButton label="Rounded" mode="rounded" onPressed={noop} variant="secondary" />
      </CatchStack>
      <CatchButton fullWidth label="Book 1 place · ₹299" onPressed={noop} size="lg" />
    </CatchStack>
  );
}

function Recipes() {
  return (
    <CatchStack gap={28}>
      <CatchStack columns={2}>
        <CatchButton label="Cancel" onPressed={noop} recipe="sheet" role="dismiss" />
        <CatchButton label="Save changes" onPressed={noop} recipe="sheet" role="commit" />
      </CatchStack>
      <CatchStack direction="row" gap={12} wrap>
        <CatchButton label="Share" leading={<Share />} onPressed={noop} recipe="command" />
      </CatchStack>
      <CatchStack direction="row" gap={12} wrap>
        <CatchButton label="Map" onPressed={noop} recipe="floating" />
        <CatchButton icon={<Pin />} label="Map" onPressed={noop} recipe="floating" />
        <CatchButton label="Type" onPressed={noop} recipe="floating" value="Run clubs" />
        <CatchButton count={3} label="Filters" onPressed={noop} recipe="floating" />
        <CatchButton icon={<Pin />} label="Map" onPressed={noop} recipe="floating" semanticsLabel="Show Sunday runs on a map" />
      </CatchStack>
      <CatchStack direction="row" gap={12} wrap>
        <CatchButton label="Primary text" onPressed={noop} recipe="text" />
        <CatchButton label="Neutral text" onPressed={noop} recipe="text" tone="neutral" />
        <CatchButton label="Delete" onPressed={noop} recipe="text" tone="danger" />
        <CatchButton label="Disabled text" onPressed={null} recipe="text" />
        <CatchButton foregroundColor="var(--catch-theme-positive-text)" label="Custom colour" onPressed={noop} recipe="text" />
        <CatchButton label="Custom padding" onPressed={noop} padding="var(--catch-space-s2) var(--catch-space-s4)" recipe="text" />
      </CatchStack>
    </CatchStack>
  );
}

/**
 * catch.button on the web, drawn to D20: every variant at each size; leading
 * and trailing glyphs, a link, an accent, disabled, loading, static and
 * rounded; then the sheet, command, floating (label, icon, value,
 * count, semantic label) and text (tones, disabled, custom color and
 * padding) recipes. Light and dark. Pressed, hovered and focused are pointer
 * and keyboard states (Interaction); large text and reduced motion follow the
 * reader's settings.
 */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><CatchStack gap={32}><Matrix /><Recipes /></CatchStack></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><CatchStack gap={32}><Matrix /><Recipes /></CatchStack></CatchSurface>
    </StoryPage>
  ),
};

function Counter() {
  const [count, setCount] = useState(0);
  return (
    <CatchStack gap={12}>
      <CatchButton label="Follow" onPressed={() => setCount((value) => value + 1)} />
      <CatchButton label="Following" onPressed={() => setCount((value) => value + 1)} status="loading" />
      <CatchText as="p" tone="primary" variant="body-small">{`Pressed ${count} times`}</CatchText>
    </CatchStack>
  );
}

/** Pointer and keyboard both press; a loading button keeps focus but ignores presses. */
export const Interaction: Story = {
  render: () => <StoryPage><CatchSurface aria-label="Interaction" as="section" block="band" padding="compact"><Counter /></CatchSurface></StoryPage>,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const follow = canvas.getByRole("button", {name: "Follow"});
    await userEvent.click(follow);
    follow.focus();
    await userEvent.keyboard("{Enter}");
    await userEvent.keyboard(" ");
    await expect(canvas.getByText("Pressed 3 times")).toBeVisible();
    const busy = canvas.getByRole("button", {name: "Following"});
    await expect(busy).toHaveAttribute("aria-busy", "true");
    await userEvent.click(busy);
    await expect(canvas.getByText("Pressed 3 times")).toBeVisible();
  },
};

/** The organizer page's Follow and Share pair, and the event booking card's action. */
export const Reference: Story = {
  render: () => (
    <>
      <ReferenceComparison
        desktop={{capture: "organizer/guest/1280", height: 56, width: 420, x: 100, y: 485}}
        label="Follow and Share"
        phone={{capture: "organizer/guest/390", height: 56, width: 358, x: 16, y: 538}}
        render={() => (
          <CatchStack columns={2} compactColumns={2} gap={8}>
            <CatchButton fullWidth label="Follow" onPressed={noop} />
            <CatchButton fullWidth label="Share" leading={<Share />} onPressed={noop} variant="secondary" />
          </CatchStack>
        )}
      />
      <ReferenceComparison
        desktop={{capture: "event/catch_full/1280", height: 62, width: 334, x: 823, y: 450}}
        label="Book"
        render={() => <CatchButton fullWidth label="Book 1 place · ₹299" onPressed={noop} size="lg" />}
      />
    </>
  ),
};

/** The system variants (ghost, accent), icon roles, fill, and secondary and ghost on a tile, a format color and ink. */
export const System: Story = {
  render: () => {
    const set = <>
      <CatchButton href="#" label="Apply for a pilot" />
      <CatchButton href="#" label="Host an event" variant="secondary" />
      <CatchButton href="#" label={`See a night on ${brand.name}`} variant="ghost" />
      <CatchButton href="#" label="Make a page like this" size="sm" variant="quiet" />
    </>;
    return (
      <CatchRoot size="expanded" theme="day">
        <CatchSurface block="plain" padding="lg">
          <CatchStack gap={24}>
            <CatchStack direction="row" gap={8} wrap>{set}<CatchSurface block="spotlight" color="games" padding="sm"><CatchButton label="Accent" onPressed={noop} variant="accent" /></CatchSurface></CatchStack>
            <CatchStack direction="row" gap={8} wrap>
              <CatchButton label="App Store" leadingIcon="download" onPressed={noop} size="md" variant="secondary" />
              <CatchButton label="Mumbai" onPressed={noop} size="sm" trailingIcon="expand" variant="secondary" />
              <CatchButton label="Play again" leadingIcon="restart" onPressed={noop} size="sm" variant="secondary" />
            </CatchStack>
            <div style={{maxWidth: 320}}><CatchButton fill label="Continue" onPressed={noop} /></div>
            <CatchSurface><CatchStack direction="row" gap={8} wrap>{set}</CatchStack></CatchSurface>
            <CatchSurface block="band" color="run"><CatchStack direction="row" gap={8} wrap>{set}</CatchStack></CatchSurface>
            <CatchSurface block="band" color="ink"><CatchStack direction="row" gap={8} wrap>{set}</CatchStack></CatchSurface>
          </CatchStack>
        </CatchSurface>
      </CatchRoot>
    );
  },
};

function RowEnds({name}: {name: string}) {
  const row = <CatchIndexRow action={{label: "Copy", onPressed: noop}} density="regular" subtitle="outmore.example/night-owls" title="Web address" />;
  return (
    <CatchStack gap={24}>
      {row}
      <CatchSurface>{row}</CatchSurface>
      <CatchNotice actions={[{label: "Try again", onPressed: noop}]} body="Check your connection." recipe="inline" title="This didn't load" tone="danger" />
      <CatchTable
        columns={[{key: "name", kind: "title", label: "Host"}, {align: "end", key: "id", label: "Actions", render: () => <CatchButton label="Open" onPressed={noop} variant="secondary" />}]}
        label={name}
        rows={[{id: "a", name: {title: "Night Owls", subtitle: "Mumbai"}}]}
      />
    </CatchStack>
  );
}

/** Flutter's `CatchButton.row`: where a row, a table's line or a notice ends, by day and at night. */
export const RowEnd: Story = {
  render: () => (
    <>
      {(["day", "night"] as const).map((theme) => (
        <CatchRoot key={theme} size="expanded" theme={theme}>
          <CatchSurface block="plain" padding="lg"><RowEnds name={theme === "day" ? "Hosts by day" : "Hosts at night"} /></CatchSurface>
        </CatchRoot>
      ))}
    </>
  ),
};
