import {brand} from "@catch/brand";
import type {ComponentProps} from "react";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchPageBody} from "./CatchPageBody";
import {CatchLegacyText, type CatchLegacyTextVariant} from "./CatchLegacyText";
import {CatchStack} from "./CatchStack";

type FoundationStoryArgs = ComponentProps<typeof CatchLegacyText>;

const meta = {
  title: "Web UI/Foundations",
  component: CatchLegacyText,
  args: {children: brand.name, variant: "bodyM"},
} satisfies Meta<FoundationStoryArgs>;

export default meta;
type Story = StoryObj<FoundationStoryArgs>;

const textVariants: readonly CatchLegacyTextVariant[] = [
  "displayXs",
  "displayS",
  "displayM",
  "displayXl",
  "titleL",
  "sectionTitle",
  "titleS",
  "bodyLead",
  "bodyL",
  "bodyM",
  "bodyS",
  "supporting",
  "supportingStrong",
  "fieldLabel",
  "statusLabel",
];

function TextRoles() {
  const variants = textVariants;
  return (
    <CatchStack gap={12}>
      {variants.map((variant) => (
        <CatchLegacyText key={variant} variant={variant}>
          {`${variant}: Thursday supper club, 8 PM`}
        </CatchLegacyText>
      ))}
    </CatchStack>
  );
}

/** Coloured sentence-case labels: supportingStrong in each palette accent. */
function AccentLabels() {
  return (
    <CatchStack direction="row" gap={28} wrap>
      {(["coral", "pink", "yellow", "mint", "indigo", "magenta"] as const).map((accent) => (
        <CatchLegacyText as="span" color={accent} key={accent} variant="supportingStrong">{`Coming on your own? (${accent})`}</CatchLegacyText>
      ))}
    </CatchStack>
  );
}

/** catch.text: every role in both themes, then the per-instance overrides. */
export const Text: Story = {
  render: () => (
    <>
      <CatchPageBody>
        <CatchStack gap={32}>
          <TextRoles />
          <CatchStack gap={12}>
            <CatchLegacyText as="h2" variant="titleL">Heading element</CatchLegacyText>
            <CatchLegacyText color="danger" variant="supporting">Danger color</CatchLegacyText>
            <CatchLegacyText color="positiveText" variant="supporting">Positive color</CatchLegacyText>
            <CatchLegacyText color="attentionText" variant="supporting">Attention color</CatchLegacyText>
            <AccentLabels />
            <CatchLegacyText textAlign="center" variant="bodyM">Centred text</CatchLegacyText>
            <CatchLegacyText maxLines={2} variant="bodyL">
              Two-line clamp. A long description of the evening wraps onto more lines than
              the role allows, so the second line ends with an ellipsis instead of growing
              the card past its bounds on narrow screens.
            </CatchLegacyText>
          </CatchStack>
        </CatchStack>
      </CatchPageBody>
      <div data-catch-theme="dark" style={{background: "var(--catch-theme-bg)"}}>
        <CatchPageBody>
          <CatchStack gap={32}>
            <TextRoles />
            <AccentLabels />
          </CatchStack>
        </CatchPageBody>
      </div>
    </>
  ),
};

function Swatch({label}: {label: string}) {
  return (
    <div style={{background: "var(--catch-theme-raised)", outline: "1px solid var(--catch-theme-line2)", padding: "var(--catch-space-s3)"}}>
      <CatchLegacyText variant="statusLabel">{label}</CatchLegacyText>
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
