import {useId, useState} from "react";
import {
  catchBandColor,
  type CatchBandGround,
  CatchBandHeader,
  CatchButton,
  CatchCheckboxInput,
  CatchChip,
  CatchConsentNote,
  CatchField,
  CatchForm,
  CatchGroundCard,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {homePageCopy} from "@content/homePage";
import {activePhoneCountry, websiteCities} from "@content/markets";
import {phoneFieldCopy} from "@content/phoneField";
import type {MarketCity} from "@content/markets/types";
import {planInterestsLead, type PlanInterest} from "../api/launchNoticeModel";
import {useAppNoticeController} from "../controllers/useAppNoticeController";
import {createSiteLeadSubmission} from "../model/websiteLead";

/** The cities a visitor can ask about: every market city that is not paused, as the city picker lists them. */
const noticeCities: readonly MarketCity[] = websiteCities.filter((city) => city.status !== "paused");
/** The form opens on the first open city; the visitor picks theirs. */
const firstCity = noticeCities.find((city) => city.status === "live") ?? noticeCities[0];

/** The kinds of plan to choose from, in the lead's order, by the page label that names each. */
const planInterests = {
  runs: "runs", courts: "courts", dinners: "dinners", quizzes: "quizzes", nightsOut: "nights_out", fitness: "fitness", workshops: "workshops", books: "books",
} as const satisfies Record<string, PlanInterest>;
/** Every label the form reads from the page. */
export const appLaunchNoticeLabelKeys = ["city", "interests", ...Object.keys(planInterests)];

function fill(template: string, values: Readonly<Record<string, string>>): string {
  return template.replace(/\{([A-Za-z0-9_]+)\}/gu, (match, token: string) => values[token] ?? match);
}

export interface AppLaunchNoticeProps {
  readonly id: string;
  readonly ground: CatchBandGround;
  readonly kicker?: string;
  readonly title?: string;
  readonly lead?: string;
  /** The words only this page has, by key (appLaunchNoticeLabelKeys): the city field's label, and the plan chips' question and names. */
  readonly labels: Readonly<Record<string, string>>;
}

/**
 * /app/'s "Get notified" band (the PlaybookStart board's app state): a
 * WhatsApp number and a city for one message the day the guest app is on
 * the stores, and new plans in that city only if ticked. It sends the same
 * request as the homepage's app band, through the same controller
 * (useAppNoticeController: joinWaitlist with notice appLaunch), with the
 * homepage's consent line and version. Ticking new plans asks what they
 * would go to; any chips they pick follow as a city_alerts lead.
 */
export function AppLaunchNotice({id, ground, kicker, title, lead, labels}: AppLaunchNoticeProps) {
  const [picked, setPicked] = useState<MarketCity | null>(null);
  const city = picked ?? firstCity;
  const [interests, setInterests] = useState<readonly PlanInterest[]>([]);
  const [interestLead] = useState(() => createSiteLeadSubmission());
  const place = {slug: city.slug, ...(picked ? {source: "picked" as const} : {})};
  const notice = useAppNoticeController(city.label, undefined, place, (phone) => {
    if (interests.length > 0) void interestLead.submit(planInterestsLead(city.label, phone, interests, place));
  });
  const toggle = (interest: PlanInterest) => setInterests((current) => Object.values(planInterests)
    .filter((item) => item === interest ? !current.includes(item) : current.includes(item)));
  const interestsLabelId = useId();
  const notify = homePageCopy.app.notify;
  return (
    <CatchSurface as="section" block="band" color={catchBandColor(ground)} id={id}>
      <CatchStack gap={24}>
        {title ? <CatchBandHeader ground={ground} kicker={kicker} lead={lead} title={title} /> : null}
        <CatchGroundCard ground={ground === "white" ? "paper" : "white"} padding="spacious">
          <CatchStack gap={12}>
            {notice.joined ? null : (
              <CatchForm aria-label={title ?? notify.action} noValidate onSubmit={notice.handleSubmit} pending={notice.sending}>
                <CatchStack gap={12}>
                  <CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} errorText={notice.status.tone === "is-error" ? notice.status.message : null}
                    inputHint={notify.phoneHint} inputMode={notice.sending ? "inactive" : "editable"} onChanged={notice.setPhone}
                    recipe="phone" required title={notify.phone} value={notice.phone} />
                  <CatchField itemLabelBuilder={(item: MarketCity) => item.label} itemValueBuilder={(item: MarketCity) => item.slug}
                    onChanged={(item: MarketCity | null) => { if (item) setPicked(item); }} recipe="select" title={labels.city ?? ""} value={city} values={noticeCities} />
                  <CatchCheckboxInput label={fill(notify.newPlans, {city: city.label})} onChanged={notice.sending ? null : notice.setNewPlans} value={notice.newPlans} />
                  {notice.newPlans && labels.interests ? (
                    <CatchStack aria-labelledby={interestsLabelId} gap={8} role="group">
                      <CatchText as="p" id={interestsLabelId} variant="label-action">{labels.interests}</CatchText>
                      <CatchStack direction="row" gap={8} wrap>
                        {Object.entries(planInterests).map(([key, interest]) => (
                          <CatchChip disabled={notice.sending} key={key} kind="filter" label={labels[key] ?? ""} onPressed={() => toggle(interest)} selected={interests.includes(interest)} />
                        ))}
                      </CatchStack>
                    </CatchStack>
                  ) : null}
                  <CatchStack align="start">
                    <CatchButton label={notify.action} onPressed={() => undefined} size="lg" status={notice.sending ? "loading" : "idle"} type="submit" />
                  </CatchStack>
                  <CatchConsentNote href="/privacy/" linkLabel={notify.privacy} text={notify.consent} />
                </CatchStack>
              </CatchForm>
            )}
            <CatchText aria-live="polite" as="p" role="status" variant="body">{notice.status.tone === "is-success" ? notice.status.message : ""}</CatchText>
          </CatchStack>
        </CatchGroundCard>
      </CatchStack>
    </CatchSurface>
  );
}
