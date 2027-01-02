import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {expect} from "storybook/test";
import {CatchBadge, type CatchBadgeTone} from "./CatchBadge";
import {CatchIcon} from "./CatchIcon";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchBadge",
  component: CatchBadge,
  args: {label: "Badge"},
} satisfies Meta<typeof CatchBadge>;

export default meta;
type Story = StoryObj<typeof meta>;

const tones: CatchBadgeTone[] = ["neutral", "success", "warning", "danger", "info", "social"];

function State({label, children}: {label: string; children: ReactNode}) {
  return (
    <CatchStack gap={8}>
      <CatchText tone="secondary" variant="label-kicker">{label}</CatchText>
      <CatchStack align="center" direction="row" gap={8} wrap>{children}</CatchStack>
    </CatchStack>
  );
}

const allTones = tones.map((tone) => <CatchBadge key={tone} label={tone} tone={tone} />);

/**
 * catch.badge on the web: every tone on the page, in a grey box, in a white
 * box and on a format color, in both themes. Each label meets AA on the fill
 * it is drawn on (CAT-271).
 */
export const Contract: Story = {
  play: checkContrast,
  parameters: {
    a11y: {test: "error"},
  },
  render: () => (
    <CatchStack gap={0}>
      {(["day", "night"] as const).map((theme) => (
        <CatchRoot key={theme} size="expanded" theme={theme}>
          <CatchSurface block="plain" padding="lg">
            <CatchStack gap={20}>
              <State label="tones">{allTones}</State>
              <State label="icon"><CatchBadge icon={<CatchIcon name="check" size={16} />} label="Collected" tone="success" /></State>
              <State label="long"><div style={{maxWidth: 140}}><CatchBadge label="A label longer than its row" /></div></State>
              <CatchSurface block="tile">
                <CatchStack gap={12}>
                  <State label="in a grey box">{allTones}</State>
                  <CatchSurface block="tile"><State label="in a white box">{allTones}</State></CatchSurface>
                </CatchStack>
              </CatchSurface>
              <CatchSurface block="spotlight" color="run"><State label="on a format color">{allTones}</State></CatchSurface>
            </CatchStack>
          </CatchSurface>
        </CatchRoot>
      ))}
    </CatchStack>
  ),
};

// Canvas resolves browser color syntax, including color-mix and translucent
// fills. Composite every ancestor: a badge on a format color is a white wash,
// so it is checked against the color under it.
async function checkContrast({canvasElement}: {canvasElement: HTMLElement}) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 1;
  const context = canvas.getContext("2d")!;
  const rgba = (value: string) => {
    context.clearRect(0, 0, 1, 1);
    context.fillStyle = value;
    context.fillRect(0, 0, 1, 1);
    return [...context.getImageData(0, 0, 1, 1).data].map((n) => n / 255);
  };
  const over = (foreground: number[], background: number[]) =>
    foreground.slice(0, 3).map((c, i) => c * foreground[3] + background[i] * (1 - foreground[3]));
  const luminance = (rgb: number[]) => rgb.map((v) => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)
    .reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0);
  const badges = canvasElement.querySelectorAll<HTMLElement>("[data-tone][data-on]:has([data-variant='label-kicker'])");
  await expect(badges.length).toBe(52);
  for (const badge of badges) {
    const ancestors: HTMLElement[] = [];
    for (let node: HTMLElement | null = badge; node; node = node.parentElement) ancestors.unshift(node);
    const background = ancestors.reduce((back, node) => over(rgba(getComputedStyle(node).backgroundColor), back), [1, 1, 1]);
    const foreground = over(rgba(getComputedStyle(badge).color), background);
    const [lo, hi] = [luminance(foreground), luminance(background)].sort((a, b) => a - b);
    await expect((hi + 0.05) / (lo + 0.05), `${badge.dataset.tone} on ${badge.dataset.on}`).toBeGreaterThanOrEqual(4.5);
  }
}
