import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchPageBody} from "./CatchPageBody";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/Foundations",
  component: CatchPageBody,
} satisfies Meta<typeof CatchPageBody>;

export default meta;
type Story = StoryObj<typeof CatchPageBody>;

function Swatch({label}: {label: string}) {
  return (
    <div style={{background: "var(--catch-theme-raised)", outline: "1px solid var(--catch-theme-line2)", padding: "var(--catch-space-s3)"}}>
      <CatchText as="p" tone="secondary" variant="label-kicker">{label}</CatchText>
    </div>
  );
}

/** catch.screen_body on the web: CatchPageBody. */
export const Layout: Story = {
  render: () => (
    <div style={{background: "var(--catch-theme-raised)"}}>
      <CatchPageBody constrainToContentWidth>
        <Swatch label="Constrained page body with gutter and default insets" />
      </CatchPageBody>
      <CatchPageBody gutter={false} pb="s8" pt="s0">
        <Swatch label="No gutter, pt s0, pb s8" />
      </CatchPageBody>
    </div>
  ),
};
