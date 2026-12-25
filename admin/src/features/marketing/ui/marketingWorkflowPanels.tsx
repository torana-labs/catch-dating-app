import {brand} from "@catch/brand";
import {
  CatchAppCaptureImage,
  CatchButton,
  CatchEmptyState,
  CatchField,
  CatchFilePickerButton,
  CatchIconAction,
  CatchIndexRow,
  CatchNotice,
  CatchRail,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
  CatchIcon,
} from "@catch/web-ui";
import {useCallback, useEffect, useState} from "react";
import {selectOptions} from "../../../shared/ui/selectOptions";
import {appScreenshotPreviewUrl, appScreenshotRawPreviewUrl} from "../assets/marketingAppScreenshotAssets";
import {readImageFileAsDataUrl} from "../renderers/marketingDraftRenderer";
import {
  exportFeatureDropPngSlides,
  marketingFeatureDropDefaults,
  renderFeatureDropPreviewUrls,
  type FeatureDropImageResolver,
  type MarketingFeatureDropAccent,
  type MarketingFeatureDropAudience,
  type MarketingFeatureDropConfig,
  type MarketingFeatureDropRegister,
} from "../renderers/marketingFeatureDropRenderer";
import type {
  AdminRecordMarketingReviewDecisionResponse,
  MarketingAppScreenshotCapture,
  MarketingContentDraftSlideImage,
  MarketingOpsBridge,
} from "../../../shared/types/adminTypes";

const featureDropFrames = 6;

function MarketingFeatureDropView({appCaptures}: {appCaptures: MarketingAppScreenshotCapture[]}) {
  const [config, setConfig] = useState<MarketingFeatureDropConfig>(() => marketingFeatureDropDefaults("members"));
  const [previewUrls, setPreviewUrls] = useState<string[]>([]);
  const [isRendering, setIsRendering] = useState(false);
  const [isExporting, setIsExporting] = useState(false);
  const [renderError, setRenderError] = useState<string | null>(null);
  const [exportResult, setExportResult] = useState<{message: string; failed: boolean} | null>(null);

  const resolveFeatureImage = useCallback<FeatureDropImageResolver>((feature, currentConfig) =>
    appScreenshotRawPreviewUrl(
      appCaptures.find((item) => item.id === feature.captureId),
      currentConfig.register
    ), [appCaptures]);

  useEffect(() => {
    let cancelled = false;
    setIsRendering(true);
    setRenderError(null);
    void renderFeatureDropPreviewUrls(config, resolveFeatureImage)
      .then((urls) => {
        if (!cancelled) setPreviewUrls(urls);
      })
      .catch((error) => {
        if (!cancelled) setRenderError(messageFrom(error, "Unable to render feature drop preview."));
      })
      .finally(() => {
        if (!cancelled) setIsRendering(false);
      });
    return () => {
      cancelled = true;
    };
  }, [config, resolveFeatureImage]);

  const updateConfig = (patch: Partial<MarketingFeatureDropConfig>) =>
    setConfig((current) => ({...current, ...patch}));
  const updateAudience = (audience: MarketingFeatureDropAudience) =>
    setConfig((current) => ({
      ...marketingFeatureDropDefaults(audience),
      register: current.register,
      showWordmark: current.showWordmark,
      monthLabel: current.monthLabel,
      coverMeta: current.coverMeta,
    }));
  const updateFeature = (
    featureId: string,
    patch: Partial<MarketingFeatureDropConfig["features"][number]>
  ) => setConfig((current) => ({
    ...current,
    features: current.features.map((feature) => feature.id === featureId ? {...feature, ...patch} : feature),
  }));
  const exportSlides = async () => {
    setIsExporting(true);
    setExportResult(null);
    try {
      const count = await exportFeatureDropPngSlides(config, resolveFeatureImage);
      setExportResult({message: `Downloaded ${count} feature-drop PNG slides.`, failed: false});
    } catch (error) {
      setExportResult({message: messageFrom(error, "Unable to export feature-drop slides."), failed: true});
    } finally {
      setIsExporting(false);
    }
  };

  const captureSlots = new Set(config.features.map((feature) => feature.captureId)).size;
  return (
    <>
      <CatchSection dividers="none" note="1080x1350 / 6 frames" title="Feature drop renderer">
        <CatchStack gap={16}>
          <CatchText as="p" tone="secondary" variant="body-small">
            This renderer follows the design-system feature-drop template: 4:5
            Instagram frames, {brand.name} wordmark, Archivo headline system, IBM Plex
            Mono labels, activity pigment as the only chroma, and approved app
            screenshots inside the template phone shell.
          </CatchText>
          <CatchNotice
            body="Phone imagery resolves from the app media bridge and prefers raw 402x874 screenshots before falling back to synced website assets."
            recipe="inline"
            title="Uses existing capture automation"
            tone="neutral"
          />
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" note={`${config.audience} / ${config.register} / ${config.accent}`} title="Template controls">
        <CatchStack gap={16}>
          <CatchRail itemWidth={220} label="Template controls" wrap="always">
            <CatchField
              onChanged={(value) => updateAudience((value ?? "") as MarketingFeatureDropAudience)}
              recipe="select"
              title="Audience"
              value={config.audience}
              {...selectOptions([{label: "Members", value: "members"}, {label: "Hosts", value: "hosts"}])}
            />
            <CatchField
              onChanged={(value) => updateConfig({register: (value ?? "") as MarketingFeatureDropRegister})}
              recipe="select"
              title="Register"
              value={config.register}
              {...selectOptions([
                {label: "Dark", value: "dark"},
                {label: "Light", value: "light"},
                {label: "System", value: "system"},
              ])}
            />
            <CatchField
              onChanged={(value) => updateConfig({accent: (value ?? "") as MarketingFeatureDropAccent})}
              recipe="select"
              title="Accent"
              value={config.accent}
              {...selectOptions([
                {label: "Run", value: "run"},
                {label: "Padel", value: "padel"},
                {label: "Yoga", value: "yoga"},
                {label: "Cycling", value: "cycling"},
                {label: "Dinner", value: "dinner"},
              ])}
            />
            <CatchField
              onChanged={(value) => updateConfig({showWordmark: value === "shown"})}
              recipe="select"
              title="Wordmark"
              value={config.showWordmark ? "shown" : "hidden"}
              {...selectOptions([{label: "Shown", value: "shown"}, {label: "Hidden", value: "hidden"}])}
            />
            <CatchField onChanged={(value) => updateConfig({coverMeta: value})} recipe="input" title="Cover meta" value={config.coverMeta} />
            <CatchField onChanged={(value) => updateConfig({monthLabel: value})} recipe="input" title="Month label" value={config.monthLabel} />
            <CatchField onChanged={(value) => updateConfig({coverHeadline: value})} recipe="input" title="Cover headline" value={config.coverHeadline} />
            <CatchField onChanged={(value) => updateConfig({outroLine: value})} recipe="input" title="Outro line" value={config.outroLine} />
          </CatchRail>
          <CatchField
            maxLines={2}
            onChanged={(value) => updateConfig({coverBody: value})}
            recipe="input"
            title="Cover body"
            value={config.coverBody}
          />
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" note={`${captureSlots} capture slots`} title="Feature slides">
        <CatchStack gap={16}>
          {appCaptures.length === 0 ? (
            <CatchEmptyState title="No app capture slots are available in the marketing bridge." variant="inline" />
          ) : null}
          <CatchRail itemWidth={280} label="Feature slides" wrap="always">
            {config.features.map((feature, index) => (
              <CatchSurface as="article" key={feature.id}>
                <CatchText as="h3" variant="label-action">Slide {index + 2} · {feature.id.replaceAll("-", " ")}</CatchText>
                <CatchField onChanged={(value) => updateFeature(feature.id, {title: value})} recipe="input" title="Title" value={feature.title} />
                <CatchField
                  maxLines={4}
                  onChanged={(value) => updateFeature(feature.id, {body: value})}
                  recipe="input"
                  title="Body"
                  value={feature.body}
                />
                <CatchField
                  onChanged={(value) => updateFeature(feature.id, {captureId: value ?? ""})}
                  recipe="select"
                  title="App capture"
                  value={feature.captureId}
                  {...selectOptions(appCaptures.map((capture) => ({
                    label: `${capture.audience} / ${capture.surface}`,
                    value: capture.id,
                  })))}
                />
              </CatchSurface>
            ))}
          </CatchRail>
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" note={isRendering ? "Rendering" : "Ready"} title="Template preview">
        <CatchStack gap={16}>
          <CatchStack direction="row" gap={12} justify="between" wrap>
            <CatchText as="p" tone="secondary" variant="body-small">
              Six export frames generated from the current editable copy.
            </CatchText>
            <CatchButton
              label={isExporting ? "Exporting" : "Download PNG slides"}
              leadingIcon="download"
              onPressed={isExporting || previewUrls.length !== featureDropFrames ? null : () => void exportSlides()}
              size="sm"
              variant="secondary"
            />
          </CatchStack>
          {renderError ? <CatchNotice body={renderError} recipe="inline" tone="danger" /> : null}
          {exportResult ? (
            <CatchNotice body={exportResult.message} recipe="inline" tone={exportResult.failed ? "danger" : "success"} />
          ) : null}
          <CatchRail itemWidth={220} label="Template preview" wrap="always">
            {previewUrls.map((url, index) => (
              <CatchAppCaptureImage
                alt={`Feature drop slide ${index + 1}`}
                caption={`${String(index + 1).padStart(2, "0")} / ${index === 0 ? "Cover" : index === featureDropFrames - 1 ? "Outro" : "Feature"}`}
                height={1350}
                key={url}
                src={url}
                width={1080}
              />
            ))}
          </CatchRail>
        </CatchStack>
      </CatchSection>
    </>
  );
}

function MarketingSlideImageEditor({
  appCaptures,
  image,
  slideId,
  onChange,
}: {
  appCaptures: MarketingAppScreenshotCapture[];
  image: MarketingContentDraftSlideImage | null;
  slideId: string;
  onChange: (image: MarketingContentDraftSlideImage | null) => void;
}) {
  const [uploadError, setUploadError] = useState<string | null>(null);
  const selectedCapture = image?.sourceType === "app_capture" && image.captureId ?
    appCaptures.find((capture) => capture.id === image.captureId) ?? null :
    null;
  const previewUrl = selectedCapture ? appScreenshotPreviewUrl(selectedCapture) : image?.url ?? null;

  const updateImage = (patch: Partial<MarketingContentDraftSlideImage>) => onChange({
    sourceType: image?.sourceType ?? "url",
    url: image?.url ?? "",
    fit: image?.fit ?? "cover",
    altText: image?.altText ?? "",
    credit: image?.credit ?? "",
    fileName: image?.fileName ?? null,
    captureId: image?.captureId ?? null,
    sourcePath: image?.sourcePath ?? null,
    websitePath: image?.websitePath ?? null,
    webPath: image?.webPath ?? null,
    ...patch,
  });
  const selectAppCapture = (captureId: string) => {
    if (!captureId) {
      onChange(null);
      return;
    }
    const capture = appCaptures.find((item) => item.id === captureId);
    if (!capture) return;
    onChange({
      sourceType: "app_capture",
      url: appScreenshotPreviewUrl(capture) ?? "",
      captureId: capture.id,
      sourcePath: capture.sourcePath,
      websitePath: capture.websitePath,
      webPath: capture.webPath,
      fileName: `${capture.id}.png`,
      altText: capture.alt,
      credit: `${brand.name} deterministic app screenshot pipeline`,
      fit: "contain",
    });
  };
  const handleUpload = async (file: File | null) => {
    if (!file) return;
    setUploadError(null);
    try {
      const dataUrl = await readImageFileAsDataUrl(file);
      onChange({
        sourceType: "upload",
        url: dataUrl,
        fileName: file.name,
        altText: image?.altText ?? "",
        credit: image?.credit ?? "",
        fit: image?.fit ?? "cover",
      });
    } catch (error) {
      setUploadError(messageFrom(error, "Unable to read the image file."));
    }
  };

  return (
    <CatchStack gap={16}>
      <CatchStack direction="row" gap={12} justify="between">
        <CatchText as="p" tone="secondary" variant="body-small">
          Use approved app screenshot slots when the post references product UI. Uploads and URLs are for sourced
          non-app imagery.
        </CatchText>
        {image?.url ? (
          <CatchIconAction icon="delete" label="Remove slide image" onPressed={() => onChange(null)} />
        ) : null}
      </CatchStack>
      <CatchField
        onChanged={(value) => selectAppCapture(value ?? "")}
        recipe="select"
        title="App screenshot"
        value={selectedCapture?.id ?? ""}
        {...selectOptions([
          {label: "No app screenshot", value: ""},
          ...appCaptures.map((capture) => ({
            label: `${capture.walkthroughStep} / ${capture.surface}`,
            value: capture.id,
          })),
        ])}
      />
      <CatchStack direction="row">
        <CatchFilePickerButton
          accept="image/*"
          label="Choose image"
          leading={<CatchIcon name="addPhoto" size={16} />}
          onChanged={(file) => void handleUpload(file)}
          semanticsLabel={`Choose image for ${slideId}`}
        />
      </CatchStack>
      {uploadError ? <CatchNotice body={uploadError} recipe="inline" tone="danger" /> : null}
      <CatchField
        onChanged={(value) =>
          value.trim() ?
            updateImage({
              sourceType: "url",
              url: value.trim(),
              captureId: null,
              sourcePath: null,
              websitePath: null,
              webPath: null,
              fileName: null,
            }) :
            onChange(null)}
        recipe="input"
        title="Image URL"
        value={image?.sourceType === "url" ? image.url : ""}
      />
      <CatchField
        onChanged={(value) => updateImage({fit: (value ?? "") as "cover" | "contain"})}
        recipe="select"
        title="Fit"
        value={image?.fit ?? "cover"}
        {...selectOptions([{label: "Cover crop", value: "cover"}, {label: "Contain", value: "contain"}])}
      />
      {previewUrl ? (
        <>
          <CatchAppCaptureImage
            alt={image?.altText || "Selected slide image"}
            height={1350}
            size="sm"
            src={previewUrl}
            width={1080}
          />
          <CatchField onChanged={(value) => updateImage({altText: value})} recipe="input" title="Alt text" value={image?.altText ?? ""} />
          <CatchField
            onChanged={(value) => updateImage({credit: value})}
            recipe="input"
            title="Credit / rights note"
            value={image?.credit ?? ""}
          />
          <CatchText as="p" tone="secondary" variant="body-meta">
            {image?.sourceType === "app_capture" ? `App screenshot slot: ${image.captureId ?? "unknown"}` :
              image?.sourceType === "upload" ? `Uploaded file: ${image.fileName ?? "local image"}` :
                "External image URL"}
          </CatchText>
        </>
      ) : (
        <CatchText as="p" tone="secondary" variant="body-meta">No image attached to this slide.</CatchText>
      )}
    </CatchStack>
  );
}

function MarketingAudit({
  bridge,
  localDecisions,
}: {
  bridge: MarketingOpsBridge;
  localDecisions: Record<string, AdminRecordMarketingReviewDecisionResponse>;
}) {
  const local = Object.values(localDecisions);
  return (
    <CatchSection
      count={bridge.auditTrail.length + local.length}
      empty={<CatchEmptyState title="No review has been recorded yet." variant="inline" />}
      title="Review receipts"
    >
      {bridge.auditTrail.map((item) => (
        <CatchIndexRow
          body={item.note || undefined}
          density="regular"
          key={`${item.targetType}-${item.targetId}`}
          subtitle={`${String(item.decision)} by ${item.reviewer ?? "unknown"}`}
          title={`${item.targetType}: ${item.targetId}`}
          wrap
        />
      ))}
      {local.map((item) => (
        <CatchIndexRow
          density="regular"
          key={item.decisionPath}
          subtitle={`${item.decisionStatus} receipt recorded at ${item.decisionPath}`}
          title={`${item.targetType}: ${item.targetId}`}
          wrap
        />
      ))}
    </CatchSection>
  );
}

function messageFrom(error: unknown, fallback: string): string {
  return error instanceof Error ? error.message : fallback;
}

export const marketingWorkflowPanels = {
  MarketingFeatureDropView,
  MarketingSlideImageEditor,
  MarketingAudit,
};
