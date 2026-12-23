import {
  CatchButton, CatchEmptyState, CatchField, CatchIndexRow, CatchSection, CatchSheet, CatchStack, CatchText,
} from "@catch/web-ui";
import {marketLabel} from "../../../shared/config/launchMarkets";
import type {FoundingOffer} from "../api/foundingPlacesRepository";
import {
  foundingReasonMaxLength, foundingTimeZone, type FoundingPlacesController, type FoundingPlacesEditor,
} from "../controllers/useFoundingPlacesController";

/** Settings → Payments' founding places, for the Admin Owner; nothing for anyone else. */
export function renderFoundingPlaces(controller: FoundingPlacesController) {
  return controller.canManage ? <FoundingPlaces controller={controller} /> : null;
}

/** "38 of 50 left · Ends 31 Jan 2027", "Sold out · 50 of 50 taken". */
function placesLine(offer: FoundingOffer): string {
  const {cap, endsAtMillis, marketId, placesLeft, status, takenCount} = offer;
  const ends = endsAtMillis === null ? null : new Intl.DateTimeFormat("en-IN",
    {dateStyle: "medium", timeZone: foundingTimeZone(marketId)}).format(endsAtMillis);
  return [
    status === "soldOut" ? "Sold out" : status === "closed" ? "Closed" : null,
    status === "open" ? `${placesLeft} of ${cap} left` : `${takenCount} of ${cap} taken`,
    ends ? `${status === "closed" ? "Ended" : "Ends"} ${ends}` : null,
  ].filter(Boolean).join(" · ");
}

function FoundingPlaces({controller}: {controller: FoundingPlacesController}) {
  const {editor, loadState, offers, unopenedCities} = controller;
  return <>
    <CatchSection title="Founding places" container="tile"
      {...(loadState === "ready" && unopenedCities.length ? {action: {label: "Open a city", onPressed: controller.startOpen}} : {})}>
      {loadState === "loading" ? <CatchText as="p" variant="body-small" tone="secondary">Loading founding places</CatchText> : null}
      {loadState === "error" ? <CatchEmptyState title="Founding places could not be loaded" message={controller.loadError ?? undefined}
        actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.refresh} />} /> : null}
      {loadState === "ready" && !offers.length ? <CatchEmptyState title="No city is open"
        message="New hosts everywhere get the standard trial." /> : null}
      {offers.map((offer) => <CatchIndexRow key={offer.marketId} density="regular" wrap title={marketLabel(offer.marketId)}
        subtitle={placesLine(offer)}
        trailing={<CatchButton label="Change" semanticsLabel={`Change ${marketLabel(offer.marketId)}`} variant="secondary" size="sm"
          onPressed={() => controller.startChange(offer)} />} />)}
    </CatchSection>
    {editor ? <FoundingPlacesSheet controller={controller} editor={editor} /> : null}
  </>;
}

function endDateHelp(marketId: string | null): string {
  const zone = marketId === null ? null : new Intl.DateTimeFormat("en-US",
    {timeZone: foundingTimeZone(marketId), timeZoneName: "longGeneric"}).formatToParts(0)
    .find((part) => part.type === "timeZoneName")?.value;
  return `Closes at the end of this day${zone ? `, ${zone}` : ""}. A past date closes the city now.`;
}

/** Opens a city, or changes one that is open. */
function FoundingPlacesSheet({controller, editor}: {controller: FoundingPlacesController; editor: FoundingPlacesEditor}) {
  const {isSaving, setDraft, trialDays, unopenedCities} = controller;
  const {draft, offer, problems, saveError} = editor;
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={() => { if (!isSaving) controller.cancel(); }}
      title={offer ? `Founding places in ${marketLabel(offer.marketId)}` : "Open a city"}
      subtitle={offer ? placesLine(offer) : undefined}
      footer={<CatchButton fullWidth label={isSaving ? "Saving" : offer ? "Save" : "Open city"}
        onPressed={isSaving ? null : () => void controller.save()} />}>
      <CatchStack gap={16}>
        <CatchText as="p" variant="body-small" tone="secondary">
          {`This is public and automatic: any eligible new host who signs up in this city takes a place and gets ${offer?.trialDays ?? trialDays} free days. ` +
            "Lowering the number never removes a place already taken."}
        </CatchText>
        {offer ? null : <CatchField recipe="select" title="City" hintText="Choose a city" value={draft.marketId} values={unopenedCities}
          itemLabelBuilder={marketLabel} errorText={problems.marketId} onChanged={(marketId) => setDraft({marketId})} />}
        <CatchField recipe="input" title="Number of places" keyboardType="number" value={draft.places} errorText={problems.places}
          onChanged={(places) => setDraft({places})} />
        <CatchField recipe="input" title="End date (optional)" keyboardType="date" value={draft.endDate} errorText={problems.endDate}
          helperText={endDateHelp(draft.marketId)} onChanged={(endDate) => setDraft({endDate})} />
        <CatchField recipe="input" title="Reason" maxLines={3} maxLength={foundingReasonMaxLength} value={draft.reason}
          errorText={problems.reason} onChanged={(reason) => setDraft({reason})} />
        {saveError ? <CatchText as="p" variant="body-small" tone="danger" role="alert">{saveError}</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}
