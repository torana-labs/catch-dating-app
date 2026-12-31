import {brand} from "@catch/brand";
import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {expect, userEvent, within} from "storybook/test";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryBadge, StoryCta, StoryPage} from "../stories/websiteV2Story";
import {CatchDateTile, type CatchDateTileProps} from "./CatchDateTile";
import {CatchIndexRow} from "./CatchIndexRow";
import {CatchRating} from "./CatchRating";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";
import {CatchSection} from "./CatchSection";

const meta = {
  title: "Web UI/CatchIndexRow",
  component: CatchIndexRow,
  args: {title: "Dinner"},
} satisfies Meta<typeof CatchIndexRow>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

function State({children, label}: {children: ReactNode; label: string}) {
  return (
    <CatchStack gap={12}>
      <CatchText tone="secondary" variant="body-meta">{label}</CatchText>
      {children}
    </CatchStack>
  );
}

function Dot() {
  return <span aria-hidden="true" style={{background: "var(--catch-theme-accent)", borderRadius: "var(--catch-radius-pill)", height: 8, width: 8}} />;
}

function States() {
  return (
    <CatchStack gap={28}>
      <State label="default"><CatchIndexRow onTap={noop} title="Dinner" /></State>
      <State label="selected, leading and trailing">
        <CatchIndexRow leading={<Dot />} onTap={noop} selected title="Social run" trailing={<CatchText tone="secondary" variant="body-meta">12</CatchText>} />
      </State>
      <State label="stacked: subtitle and footer, as a link">
        <CatchIndexRow
          footer={<><StoryBadge label={`On ${brand.name}`} tone="catch" /><CatchText tone="primary" variant="label-action">₹500</CatchText></>}
          href="#long-run"
          leading={<CatchDateTile dateTime="2026-11-02" day="2" ground="pink" month="Nov" weekday="Sun" />}
          subtitle="6:30 AM · Carter Road jetty"
          title="Sunday Long Run"
          trailing={<StoryCta label="Book" primary />}
        />
      </State>
      <State label="disabled"><CatchIndexRow onTap={null} title="Coming soon" /></State>
    </CatchStack>
  );
}

/** catch.index_row on the web: every Flutter contract state, the stacked row, and dark. */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const [selected] = canvas.getAllByRole("button", {name: "Social run 12"});
    await expect(selected).toHaveAttribute("aria-current", "true");
    await expect(getComputedStyle(selected).backgroundColor).not.toBe("rgba(0, 0, 0, 0)");
    const [link] = canvas.getAllByRole("link", {name: /Sunday Long Run/});
    await userEvent.tab();
    await expect(canvas.getAllByRole("button", {name: "Dinner"})[0]).toHaveFocus();
    await expect(link).toHaveAttribute("href", "#long-run");
  },
};

type EventRow = CatchDateTileProps & {
  cta: string;
  note: string;
  price: string;
  primary?: boolean;
  source: "catch" | "luma";
  subtitle: string;
  title: string;
};

const events: EventRow[] = [
  {cta: "Book", dateTime: "2026-11-02", day: "2", ground: "coral", month: "Nov", note: "31 spots left", price: "Free", primary: true,
    source: "catch", subtitle: "6:30 AM · Carter Road jetty", title: "Sunday Social Run", weekday: "Sun"},
  {cta: "Book", dateTime: "2026-11-05", day: "5", ground: "paper", month: "Nov", note: "18 spots left", price: "Free", primary: true,
    source: "catch", subtitle: "7:00 PM · Carter Road", title: "Wednesday Tempo 6K", weekday: "Wed"},
  {cta: "Tickets ↗", dateTime: "2026-11-15", day: "15", ground: "indigo", month: "Nov", note: "Selling fast", price: "₹799",
    source: "luma", subtitle: "5:30 PM · Worli Sea Face, then Bayview rooftop", title: "Run & Rave: Sunset Edition", weekday: "Sat"},
  {cta: "Book", dateTime: "2026-11-23", day: "23", ground: "mint", month: "Nov", note: "Water and gels included", price: "₹299", primary: true,
    source: "catch", subtitle: "6:00 AM · Bandstand to Worli and back", title: "Half-marathon training: 15K", weekday: "Sun"},
  {cta: "Remind me", dateTime: "2026-11-30", day: "30", ground: "paper", month: "Nov", note: "Booking opens 23 Nov", price: "Free",
    source: "catch", subtitle: "6:30 AM · Carter Road jetty", title: "Sunday Social Run", weekday: "Sun"},
];

function EventRows() {
  return events.map(({cta, note, price, primary, source, subtitle, title, ...date}) => (
    <CatchIndexRow
      footer={
        <>
          <StoryBadge label={source === "catch" ? `On ${brand.name}` : "Luma"} tone={source} />
          <CatchText tone="primary" variant="label-action">{price}</CatchText>
          <CatchText tone="secondary" variant="body-meta">{note}</CatchText>
        </>
      }
      href="#event"
      key={date.dateTime}
      leading={<CatchDateTile {...date} />}
      subtitle={subtitle}
      title={title}
      titleMaxLines={2}
      trailing={<StoryCta label={cta} primary={primary} />}
    />
  ));
}

/** The organizer page's "Coming up" list: date tile, two fact lines, source badge and booking call. */
export const Reference: Story = {
  render: () => (
    <ReferenceComparison
      desktop={{capture: "organizer/guest/1280", height: 570, width: 630, x: 556, y: 162}}
      label="Event rows"
      phone={{capture: "organizer/guest/390", height: 680, width: 366, x: 12, y: 1352}}
      render={() => <div><EventRows /></div>}
    />
  ),
};

/** The system ListRow (a density is set): leading icon, date, marker, rank and time; body, meta, status, value, progress, action and chevron; wrapping. */
export const SystemRows: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchSurface block="plain" padding="lg">
        <CatchStack direction="row" equal gap={32}>
          <CatchSection title="system-leading">
            <CatchIndexRow density="regular" icon="people" subtitle="A group, a partner or a prompt." title="A reason to say hello" wrap />
            <CatchIndexRow date={{day: "Thu", date: 7, format: "games"}} density="regular" href="#" meta="32 of 40 booked" title="Thursday Evening Pub Quiz" />
            <CatchIndexRow density="compact" marker={{tone: "warning"}} title="Arrival message to send" />
            <CatchIndexRow density="compact" rank={1} title="Quizzy Rascals" value="41" />
            <CatchIndexRow body="Partner rotations run on a timer." density="regular" marker={{tone: "format", format: "games", live: true, size: 12}} time="8:16 PM" title="Round two" wrap />
          </CatchSection>
          <CatchSection title="system-trailing">
            <CatchIndexRow badge={{label: "Booked here", tone: "success"}} density="regular" subtitle="Sunday Social Run · Oct 2026" title="Riya S." />
            <CatchIndexRow badge={{label: "Booked here", tone: "success"}} density="regular" title="Neha K." titleMark={<CatchRating label="4 out of 5" value={4} />} wrap />
            <CatchIndexRow density="regular" status="8 left" statusTone="warning" subtitle="Sat 6:30 PM" title="Saturday Game Night" />
            <CatchIndexRow density="regular" progress={{value: 24, max: 40, label: "Booked"}} title="Salt Air Social Run" value="24" />
            <CatchIndexRow action={{label: "Remind"}} density="regular" subtitle="Hasn’t paid yet" title="Asha Rao" />
            <CatchIndexRow action={{label: "Pass"}} chevron density="regular" href="#" subtitle="Opens the booking; Pass is its own button" title="Sunday 10K" wrap />
            <CatchIndexRow density="regular" href="#" subtitle="Your monthly email" title="Community newsletter" />
            <CatchIndexRow density="regular" href="#" selected subtitle="A promoter who brings friends" title="Partner · Meera" />
          </CatchSection>
          <CatchSection title="system-wrap">
            <CatchIndexRow density="roomy" rank={1} subtitle="Pick something you’d actually enjoy. Every plan shows who’s hosting, where you meet and who it suits." title="Find a plan" wrap />
            <CatchIndexRow density="roomy" rank={2} subtitle="Your host has the first ten minutes planned: a group, a game or a first hello." title="Show up" wrap />
          </CatchSection>
        </CatchStack>
      </CatchSurface>
    </CatchRoot>
  ),
};
