import {monthDayYear, readerTimeZone} from "@catch/web-data/dates";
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
import {errorText} from "../../../shared/errors/errorText";
import {selectOptions} from "../../../shared/ui/selectOptions";
import {appScreenshotPreviewUrl, appScreenshotRawPreviewUrl} from "../model/marketingAppScreenshotAssets";
import {decisionLabel, decisionTarget} from "../model/marketingDraftHelpers";
import {readImageFileAsDataUrl} from "../model/marketingDraftRenderer";
import {
  exportFeatureDropPngSlides,
  marketingFeatureDropDefaults,
  renderFeatureDropPreviewUrls,
  type FeatureDropImageResolver,
  type MarketingFeatureDropAccent,
  type MarketingFeatureDropAudience,
  type MarketingFeatureDropConfig,
  type MarketingFeatureDropRegister,
} from "../model/marketingFeatureDropRenderer";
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
        if (!cancelled) setRenderError(errorText(error, "The preview could not be drawn. Try again."));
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
      setExportResult({message: `Downloaded ${count} slides.`, failed: false});
    } catch (error) {
      setExportResult({message: errorText(error, "The slides were not downloaded. Try again."), failed: true});
    } finally {
      setIsExporting(false);
    }
  };

  const captureSlots = new Set(config.features.map((feature) => feature.captureId)).size;
  return (
    <>
      <CatchSection dividers="none" title="Post about new features">
        <CatchStack gap={16}>
          <CatchText as="p" tone="secondary" variant="body-small">
            Six slides for Instagram in {brand.name}'s look: a cover, one slide for each feature with an app screenshot, and a last slide.
          </CatchText>
          
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" title="Look and words">
        <CatchStack gap={16}>
          <CatchRail itemWidth={220} label="Look and words" wrap="always">
            <CatchField
              onChanged={(value) => updateAudience((value ?? "") as MarketingFeatureDropAudience)}
              recipe="select"
              title="Who it is for"
              value={config.audience}
              {...selectOptions([{label: "Guests", value: "members"}, {label: "Hosts", value: "hosts"}])}
            />
            <CatchField
              onChanged={(value) => updateConfig({register: (value ?? "") as MarketingFeatureDropRegister})}
              recipe="select"
              title="Background"
              value={config.register}
              {...selectOptions([
                {label: "Dark", value: "dark"},
                {label: "Light", value: "light"},
                {label: "Follows the phone", value: "system"},
              ])}
            />
            <CatchField
              onChanged={(value) => updateConfig({accent: (value ?? "") as MarketingFeatureDropAccent})}
              recipe="select"
              title="Color"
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
              title="Logo"
              value={config.showWordmark ? "shown" : "hidden"}
              {...selectOptions([{label: "Shown", value: "shown"}, {label: "Hidden", value: "hidden"}])}
            />
            <CatchField onChanged={(value) => updateConfig({coverMeta: value})} recipe="input" title="Small line on the cover" value={config.coverMeta} />
            <CatchField onChanged={(value) => updateConfig({monthLabel: value})} recipe="input" title="Month" value={config.monthLabel} />
            <CatchField onChanged={(value) => updateConfig({coverHeadline: value})} recipe="input" title="Title on the cover" value={config.coverHeadline} />
            <CatchField onChanged={(value) => updateConfig({outroLine: value})} recipe="input" title="Line on the last slide" value={config.outroLine} />
          </CatchRail>
          <CatchField
            maxLines={2}
            onChanged={(value) => updateConfig({coverBody: value})}
            recipe="input"
            title="Text on the cover"
            value={config.coverBody}
          />
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" title="Slides about features">
        <CatchStack gap={16}>
          {appCaptures.length === 0 ? (
            <CatchEmptyState title="There are no app screenshots to choose from yet." variant="inline" />
          ) : null}
          <CatchRail itemWidth={280} label="Slides about features" wrap="always">
            {config.features.map((feature, index) => (
              <CatchSurface as="article" key={feature.id}>
                <CatchText as="h3" variant="label-action">Slide {index + 2} · {feature.id.replaceAll("-", " ")}</CatchText>
                <CatchField onChanged={(value) => updateFeature(feature.id, {title: value})} recipe="input" title="Title" value={feature.title} />
                <CatchField
                  maxLines={4}
                  onChanged={(value) => updateFeature(feature.id, {body: value})}
                  recipe="input"
                  title="Text"
                  value={feature.body}
                />
                <CatchField
                  onChanged={(value) => updateFeature(feature.id, {captureId: value ?? ""})}
                  recipe="select"
                  title="App screenshot"
                  value={feature.captureId}
                  {...selectOptions(appCaptures.map((capture) => ({
                    label: `${capture.audience} · ${capture.surface}`,
                    value: capture.id,
                  })))}
                />
              </CatchSurface>
            ))}
          </CatchRail>
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" note={isRendering ? "Drawing" : undefined} title="How it looks">
        <CatchStack gap={16}>
          <CatchStack direction="row" gap={12} justify="between" wrap>
            <CatchText as="p" tone="secondary" variant="body-small">
              The six slides, with your words.
            </CatchText>
            <CatchButton
              label={isExporting ? "Downloading" : "Download the slides"}
              leadingIcon="download"
              onPressed={isExporting || previewUrls.length !== featureDropFrames ? null : () => void exportSlides()}
              variant="secondary"
            />
          </CatchStack>
          {renderError ? <CatchNotice body={renderError} recipe="inline" tone="danger" /> : null}
          {exportResult ? (
            <CatchNotice body={exportResult.message} recipe="inline" tone={exportResult.failed ? "danger" : "success"} />
          ) : null}
          <CatchRail itemWidth={220} label="How it looks" wrap="always">
            {previewUrls.map((url, index) => (
              <CatchAppCaptureImage
                alt={`Slide ${index + 1}`}
                caption={`${index + 1}. ${index === 0 ? "Cover" : index === featureDropFrames - 1 ? "Last slide" : "Feature"}`}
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
      setUploadError(errorText(error, "The image could not be read. Choose it again or try another one."));
    }
  };

  return (
    <CatchStack gap={16}>
      <CatchStack direction="row" gap={12} justify="between">
        <CatchText as="p" tone="secondary" variant="body-small">
          To show the app, choose an app screenshot. Upload a picture or paste a link for anything else.
        </CatchText>
        {image?.url ? (
          <CatchIconAction icon="delete" label="Remove the picture" onPressed={() => onChange(null)} />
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
            label: `${capture.walkthroughStep} · ${capture.surface}`,
            value: capture.id,
          })),
        ])}
      />
      <CatchStack direction="row">
        <CatchFilePickerButton
          accept="image/*"
          label="Choose a picture"
          size="sm"
          leading={<CatchIcon name="addPhoto" size={16} />}
          onChanged={(file) => void handleUpload(file)}
          semanticsLabel={"Choose a picture for this slide"}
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
        title="Link to a picture"
        value={image?.sourceType === "url" ? image.url : ""}
      />
      <CatchField
        onChanged={(value) => updateImage({fit: (value ?? "") as "cover" | "contain"})}
        recipe="select"
        title="How it fits"
        value={image?.fit ?? "cover"}
        {...selectOptions([{label: "Fill the slide, cut the edges", value: "cover"}, {label: "Show all of it", value: "contain"}])}
      />
      {previewUrl ? (
        <>
          <CatchAppCaptureImage
            alt={image?.altText || "The picture on this slide"}
            height={1350}
            size="sm"
            src={previewUrl}
            width={1080}
          />
          <CatchField onChanged={(value) => updateImage({altText: value})} recipe="input" title="What the picture shows, for people who can't see it" value={image?.altText ?? ""} />
          <CatchField
            onChanged={(value) => updateImage({credit: value})}
            recipe="input"
            title="Who made it, and why we may use it"
            value={image?.credit ?? ""}
          />
          <CatchText as="p" tone="secondary" variant="body-meta">
            {image?.sourceType === "app_capture" ? "App screenshot" :
              image?.sourceType === "upload" ? `From your computer: ${image.fileName ?? "a picture"}` :
                "From a link"}
          </CatchText>
        </>
      ) : (
        <CatchText as="p" tone="secondary" variant="body-meta">No picture on this slide.</CatchText>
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
      empty="Nothing has been decided yet."
      title="Decisions"
    >
      {bridge.auditTrail.map((item) => (
        <CatchIndexRow
          body={item.note || undefined}
          density="regular"
          key={`${item.targetType}-${item.targetId}`}
          subtitle={[decisionLabel(item.decision),  item.reviewedAt ? monthDayYear(item.reviewedAt, readerTimeZone) : null].filter(Boolean).join(" · ")}
          title={decisionTarget(bridge, item.targetType, item.targetId)}
          wrap
        />
      ))}
      {local.map((item) => (
        <CatchIndexRow
          density="regular"
          key={item.decisionPath}
          subtitle={`${decisionLabel(item.decision)} · just now`}
          title={decisionTarget(bridge, item.targetType, item.targetId)}
          wrap
        />
      ))}
    </CatchSection>
  );
}

export const marketingWorkflowPanels = {
  MarketingFeatureDropView,
  MarketingSlideImageEditor,
  MarketingAudit,
};
