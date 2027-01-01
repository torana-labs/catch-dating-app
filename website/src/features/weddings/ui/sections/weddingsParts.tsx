import {
  CatchAppCaptureImage,
  CatchDeviceFrame,
  CatchIndexRow,
  CatchSection,
  CatchStack,
  CatchText,
  type CatchAppCaptureImageProps,
  type CatchIconName,
  type CatchTextTone,
} from "@catch/web-ui";
import {brand} from "@content/brand";
import type {WeddingsScreen} from "@content/weddings";
import {captureSlot, type CaptureSlots} from "../../../../shared/media/captureSlot";

export type Screens = Record<string, CatchAppCaptureImageProps | null>;

/**
 * Every programme screen the page shows, by capture slot. Each slot is named
 * literally so tool/marketing/capture_manifest.json's page bindings can be
 * checked against the page (marketingCaptures.test.tsx).
 */
export function weddingScreens(captures: CaptureSlots): Screens {
  return {
    "wedding-rsvp": captureSlot(captures, "wedding-rsvp"),
    "wedding-itinerary": captureSlot(captures, "wedding-itinerary"),
    "wedding-whatsapp": captureSlot(captures, "wedding-whatsapp"),
    "wedding-ids": captureSlot(captures, "wedding-ids"),
    "wedding-door": captureSlot(captures, "wedding-door"),
    "wedding-departures": captureSlot(captures, "wedding-departures"),
    "wedding-driver": captureSlot(captures, "wedding-driver"),
    "wedding-message": captureSlot(captures, "wedding-message"),
    "wedding-family": captureSlot(captures, "wedding-family"),
    "wedding-guests": captureSlot(captures, "wedding-guests"),
    "wedding-rooms": captureSlot(captures, "wedding-rooms"),
    "wedding-live": captureSlot(captures, "wedding-live"),
    "wedding-reconcile": captureSlot(captures, "wedding-reconcile"),
    "wedding-hotel": captureSlot(captures, "wedding-hotel"),
  };
}

/** A desktop screen in the quiet browser window (W1), with the line under it. */
export function BrowserShot({screens, slot, address, caption, tone = "secondary"}: {
  screens: Screens;
  slot: string;
  address: string;
  caption?: string;
  tone?: CatchTextTone;
}) {
  const screen = screens[slot];
  if (!screen) return null;
  return (
    <CatchStack gap={16}>
      <CatchDeviceFrame address={`${brand.web.domain}${address}`} kind="browser"><CatchAppCaptureImage {...screen} caption={undefined} /></CatchDeviceFrame>
      {caption ? <CatchText tone={tone} variant="body-meta">{caption}</CatchText> : null}
    </CatchStack>
  );
}

/** A phone screen with its caption under it. */
export function PhoneShot({screens, screen: {slot, caption, detail}, size = "sm"}: {screens: Screens; screen: WeddingsScreen; size?: "sm" | "fill"}) {
  const screen = screens[slot];
  if (!screen) return null;
  return (
    <CatchStack align="center" gap={12}>
      <CatchAppCaptureImage {...screen} caption={undefined} size={size} />
      <CatchStack align="center" gap={4}>
        <CatchText align="center" variant={detail ? "label-action" : "body-meta"}>{caption}</CatchText>
        {detail ? <CatchText align="center" tone="secondary" variant="body-meta">{detail}</CatchText> : null}
      </CatchStack>
    </CatchStack>
  );
}

/** A section opening: a colored kicker over a display headline, across from its lead on a wide page. */
export function HeadingRow({id, kicker, title, body, tone = "secondary", size = "display-xl", as = "h2"}: {
  id?: string;
  kicker: string;
  title: string;
  body: string;
  tone?: CatchTextTone;
  size?: "display-xl" | "display-lg";
  as?: "h2" | "h3";
}) {
  return (
    <CatchStack align="end" collapseBelow="expanded" direction="row" equal gap={48}>
      <CatchStack gap={12}>
        <CatchText tone={tone} variant="label-kicker">{kicker}</CatchText>
        <CatchText as={as} id={id} variant={size}>{title}</CatchText>
      </CatchStack>
      <CatchText tone="secondary" variant="body-lead">{body}</CatchText>
    </CatchStack>
  );
}

export function Points({points}: {points: readonly {icon: string; title: string; body: string}[]}) {
  return (
    <CatchSection dividers="none">
      {points.map((point) => <CatchIndexRow density="regular" icon={point.icon as CatchIconName} key={point.title} subtitle={point.body} title={point.title} wrap />)}
    </CatchSection>
  );
}
