import {brand} from "@catch/brand";
import {
  CatchAppCaptureImage,
  CatchButton,
  CatchNotice,
  CatchRail,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import type {MarketingContentDraft} from "../../../shared/types/adminTypes";
import {exportBlockerForDraft} from "../controllers/marketingDraftHelpers";
import {exportDraftPngSlides} from "../renderers/marketingDraftRenderer";

/** A draft's slides side by side, with the downloads for a manual upload. */
function MarketingDraftPreview({
  additionalExportBlocker,
  draft,
}: {
  additionalExportBlocker?: string;
  draft: MarketingContentDraft;
}) {
  const [isExporting, setIsExporting] = useState(false);
  const [result, setResult] = useState<{message: string; failed: boolean} | null>(null);
  const exportBlocker = additionalExportBlocker ?? exportBlockerForDraft(draft);
  const blocked = Boolean(exportBlocker) || draft.slides.length === 0;

  const downloadImages = async () => {
    setIsExporting(true);
    setResult(null);
    try {
      const count = await exportDraftPngSlides(draft);
      setResult({message: `Downloaded ${count} PNG slide${count === 1 ? "" : "s"}.`, failed: false});
    } catch (error) {
      setResult({message: error instanceof Error ? error.message : "Unable to export PNG slides.", failed: true});
    } finally {
      setIsExporting(false);
    }
  };
  const downloadJson = () => {
    const link = document.createElement("a");
    link.href = `data:application/json;charset=utf-8,${encodeURIComponent(JSON.stringify(draft, null, 2))}`;
    link.download = `${draft.id}.json`;
    link.click();
  };

  return (
    <CatchStack gap={16}>
      <CatchStack direction="row" gap={12} justify="between" wrap>
        <CatchStack gap={4}>
          <CatchText as="p" variant="label-action">{draft.tone.replaceAll("-", " ")} preview</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">
            {draft.delivery?.currentExport ?? "copy and layout preview"} / no auto-posting
          </CatchText>
        </CatchStack>
        <CatchStack direction="row" gap={8} wrap>
          <CatchButton label="Download JSON" leadingIcon="download" onPressed={downloadJson} size="sm" variant="secondary" />
          <CatchButton
            label={isExporting ? "Exporting" : "Download PNG slides"}
            leadingIcon="download"
            onPressed={blocked || isExporting ? null : () => void downloadImages()}
            size="sm"
            variant="secondary"
          />
        </CatchStack>
      </CatchStack>
      {result ? <CatchNotice body={result.message} recipe="inline" tone={result.failed ? "danger" : "success"} /> : null}
      {exportBlocker ? <CatchNotice body={exportBlocker} recipe="inline" tone="warning" /> : null}
      <CatchText as="p" tone="secondary" variant="body-meta">
        Export design: {brand.name} _ logo text, Archivo token headlines, IBM Plex Mono labels, SF body
      </CatchText>
      <CatchRail itemWidth={280} label={`${draft.tone} carousel preview`} wrap="never">
        {draft.slides.map((slide, index) => (
          <CatchSurface as="article" key={slide.id}>
            <CatchStack direction="row" justify="between">
              <CatchText tone="secondary" variant="body-meta">{index + 1}/{draft.slides.length}</CatchText>
              <CatchText tone="secondary" variant="body-meta">{slide.role}</CatchText>
            </CatchStack>
            {slide.image?.url ? (
              <CatchAppCaptureImage alt={slide.image.altText || ""} height={1350} src={slide.image.url} width={1080} />
            ) : null}
            <CatchText as="h4" variant="label-action">{slide.headline}</CatchText>
            <CatchText as="p" tone="secondary" variant="body-small">{slide.body}</CatchText>
          </CatchSurface>
        ))}
      </CatchRail>
    </CatchStack>
  );
}

export const marketingPreviewPanels = {MarketingDraftPreview};
