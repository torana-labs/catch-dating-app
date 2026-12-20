import {CatchGroundCard, CatchIndexRow, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {interpolateContent as fill} from "@content/interpolate";
import {salesDemoCopy} from "../../content/salesDemo";
import type {SalesDemoReady} from "./salesDemoModel";

/**
 * "Your club is ready": the host's own page and the form we rebuilt for
 * them, shown only after the server has checked they are the invited
 * contact. Nothing here is editable; editing happens in the Host app.
 */
export function SalesDemoReadyView({ready}: {ready: SalesDemoReady}) {
  const organizer = ready.organizer;
  const form = ready.form;
  const place = organizer ? [organizer.area, organizer.cityName].filter(Boolean).join(", ") : "";
  return <>
    {organizer ? <CatchGroundCard ground="white" outlined>
      <CatchStack gap={8}>
        <CatchText as="h2" variant="title-row">{salesDemoCopy.yourProfile}</CatchText>
        <CatchText as="p" variant="title-row">{organizer.name}</CatchText>
        {organizer.categoryLabel || place ? <CatchText as="p" tone="secondary" variant="body-small">
          {[organizer.categoryLabel, place].filter(Boolean).join(" · ")}
        </CatchText> : null}
        {organizer.description ? <CatchText as="p" variant="body">{organizer.description}</CatchText> : null}
        {organizer.instagramHandle ? <CatchText as="p" tone="secondary" variant="body-small">
          {fill(salesDemoCopy.instagramLine, {handle: organizer.instagramHandle})}
        </CatchText> : null}
      </CatchStack>
    </CatchGroundCard> : null}
    {form ? <CatchGroundCard ground="white" outlined>
      <CatchStack gap={12}>
        <CatchStack gap={4}>
          <CatchText as="h2" variant="title-row">{salesDemoCopy.yourForm}</CatchText>
          <CatchText as="p" variant="body">{form.title}</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">
            {form.source === "imported" ? salesDemoCopy.importedFormNote : salesDemoCopy.templateFormNote}
          </CatchText>
        </CatchStack>
        {form.questions.length ? <CatchSection dividers="between" title={fill(salesDemoCopy.questionCount, {count: String(form.questions.length)})}>
          {form.questions.map((question, index) => <CatchIndexRow density="compact" key={`${index}-${question.label}`}
            marker={{kind: "number", value: index + 1}} wrap
            title={question.required ? `${question.label} (${salesDemoCopy.requiredQuestion})` : question.label}
            subtitle={question.options.length ? question.options.join(" · ") : undefined} />)}
        </CatchSection> : null}
        {form.conditional ? <CatchText as="p" tone="secondary" variant="body-small">{salesDemoCopy.branchingNote}</CatchText> : null}
      </CatchStack>
    </CatchGroundCard> : null}
  </>;
}
