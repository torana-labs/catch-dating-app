import {
  CatchButton,
  CatchCheckboxInput,
  CatchChoiceInput,
  CatchField,
  CatchFlowLayout,
  CatchForm,
  CatchGroundCard,
  CatchLoadingIndicator,
  CatchRoot,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import type {FormEvent} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {agentConnectCopy as copy} from "../../../content/agents";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {SignInButton} from "../../account/ui/SignInSheet";
import {agentName, organizerName, requestLead, requestTitle, type AgentConnection} from "../model/agentsModel";
import {useAgentConnectController, type AgentConnectController} from "../controllers/useAgentConnectController";
import {newOrganizerCities} from "../controllers/useNewOrganizerController";

export function AgentConnectPage() {
  return <AgentConnectView {...useAgentConnectController()} />;
}

/** The step's headline and lead. The agent is named only once its request has loaded. */
function head({phase, connection, organizer}: AgentConnectController): {title: string; lead?: string} {
  const agent = agentName(connection?.clientName ?? "");
  switch (phase) {
  case "signedOut": return {title: copy.title, lead: copy.signedOut.lead};
  case "phoneNeeded": return {title: copy.title, lead: copy.phoneNeeded.lead};
  case "expired": return copy.expired;
  case "failed": return {title: copy.title, lead: copy.failed};
  case "noOrganizers": return {title: copy.noOrganizers.title, lead: copy.noOrganizers.lead};
  case "answered": return {title: fill(copy.answered.title, {agent}), lead: copy.answered.lead};
  case "unsafe": return {title: fill(copy.unsafe.title, {agent}), lead: copy.unsafe.lead};
  case "ready": return connection ? {title: requestTitle(connection, organizer), lead: requestLead(connection)} :
    {title: copy.title};
  default: return {title: copy.title};
  }
}

/**
 * /agents/connect/: an organizer's team member lets an outside AI agent act as
 * them for one organizer, with the scopes they tick, or sends it away. The
 * agent's own sign-in opens the page and gets the browser back afterwards.
 * The page is private and out of search.
 */
export function AgentConnectView(props: AgentConnectController) {
  const {phase, connection} = props;
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader variant="minimal" />
      <WebsitePageMain id="agent-connect">
        <CatchFlowLayout {...head(props)}>
          {phase === "loading" ? <CatchStack align="center" gap={8} role="status">
            <CatchLoadingIndicator />
            <CatchText tone="secondary" variant="body-small">{copy.loading}</CatchText>
          </CatchStack> : null}
          {phase === "signedOut" ? <CatchGroundCard ground="white" outlined>
            <CatchStack align="start">
              <SignInButton label={copy.signedOut.action} size="md" variant="primary" />
            </CatchStack>
          </CatchGroundCard> : null}
          {phase === "phoneNeeded" ? <CatchGroundCard ground="white" outlined>
            <CatchStack align="start">
              {/* Linking a phone keeps the same account, so only this callback says the request can be read now. */}
              <SignInButton label={copy.phoneNeeded.action} onSignedIn={props.refresh} size="md" variant="primary" />
            </CatchStack>
          </CatchGroundCard> : null}
          {phase === "failed" ? <CatchStack align="start">
            <CatchButton label={copy.retry} onPressed={props.refresh} size="md" variant="secondary" />
          </CatchStack> : null}
          {phase === "noOrganizers" ? <NewOrganizer {...props} /> : null}
          {phase === "answered" ? <CatchStack align="start">
            <CatchButton label={copy.answered.action} onPressed={props.returnToAgent} size="md" variant="secondary" />
          </CatchStack> : null}
          {phase === "ready" && connection ? <RequestSections {...props} connection={connection} /> : null}
          {props.decideFailed && (phase === "ready" || phase === "noOrganizers") ?
            <CatchText as="p" role="alert" tone="danger" variant="body-small">{copy.decideFailed}</CatchText> : null}
        </CatchFlowLayout>
      </WebsitePageMain>
      <PublicSiteFooter variant="minimal" />
    </CatchRoot>
  );
}

const noop = () => undefined;

/** Name and city, then what will be created in the command's own words, then the consent step. */
function NewOrganizer(props: AgentConnectController) {
  const {newOrganizer: form} = props;
  const words = copy.noOrganizers;
  const problem = form.problem ?
    <CatchText as="p" role="alert" tone="danger" variant="body-small">{copy.newOrganizerProblems[form.problem]}</CatchText> : null;
  if (form.summary) {
    return (
      <CatchGroundCard ground="white" outlined>
        <CatchStack gap={12}>
          <CatchStack gap={4} role="status">
            <CatchText as="h2" variant="display-xs">{form.summary.headline}</CatchText>
            {form.summary.lines.map((line) => <CatchText as="p" key={line} tone="secondary" variant="body-small">{line}</CatchText>)}
          </CatchStack>
          <CatchStack direction="row" gap={8} wrap>
            <CatchButton label={words.create} onPressed={form.create} size="md" status={form.busy ? "loading" : "idle"} variant="primary" />
            <CatchButton label={words.back} onPressed={form.busy ? null : form.back} size="md" variant="secondary" />
          </CatchStack>
          {problem}
        </CatchStack>
      </CatchGroundCard>
    );
  }
  const inputMode = form.busy ? "inactive" : "editable";
  // Without this the browser submits the form and drops the request from the address.
  const submit = (event: FormEvent) => {
    event.preventDefault();
    form.review();
  };
  return (
    <CatchGroundCard ground="white" outlined>
      <CatchForm aria-label={words.title} noValidate onSubmit={submit} pending={form.busy}>
        <CatchStack gap={12}>
          <CatchField autoComplete="organization" errorText={form.missing.name ? words.nameRequired : null} inputHint={words.nameHint}
            inputMode={inputMode} labelMode="visible" maxLength={120} onChanged={form.setName} recipe="input" required title={words.name}
            value={form.name} />
          <CatchField<string> errorText={form.missing.city ? words.cityRequired : null} hintText={words.cityHint} inputMode={inputMode}
            itemLabelBuilder={(id) => newOrganizerCities.find((city) => city.id === id)?.label ?? id} labelMode="visible"
            onChanged={form.setCity} recipe="select" required title={words.city} value={form.cityId}
            values={newOrganizerCities.map((city) => city.id)} />
          <CatchStack direction="row" gap={8} wrap>
            <CatchButton label={words.continue} onPressed={noop} size="md" status={form.busy ? "loading" : "idle"} type="submit"
              variant="primary" />
            <CancelButton {...props} />
          </CatchStack>
          {problem}
        </CatchStack>
      </CatchForm>
    </CatchGroundCard>
  );
}

function CancelButton({cancel, deciding}: AgentConnectController) {
  return <CatchButton label={copy.cancel} onPressed={deciding ? null : cancel} size="md"
    status={deciding === "deny" ? "loading" : "idle"} variant="secondary" />;
}

/** The organizer when there is a choice, the scopes to tick, and the answer. */
function RequestSections(props: AgentConnectController & {connection: AgentConnection}) {
  const {connection, organizer, scopes, deciding} = props;
  const {organizers} = connection;
  return (
    <>
      {organizers.length > 1 ? <CatchSection dividers="none" title={copy.organizer.title}>
        <CatchStack aria-label={copy.organizer.title} role="group">
          <CatchChoiceInput
            itemLabelBuilder={(item) => organizerName(item.name)}
            itemSubtitleBuilder={(item) => copy.organizer[item.role]}
            onChanged={deciding ? null : (items) => [...items].forEach((item) => props.chooseOrganizer(item.organizerId))}
            recipe="described"
            selected={new Set(organizer ? [organizer] : [])}
            values={organizers}
          />
        </CatchStack>
      </CatchSection> : null}
      <CatchSection dividers="none" title={copy.scopes}>
        {scopes.length ? <CatchGroundCard>
          <CatchStack gap={16}>
            {scopes.map((scope) => <CatchCheckboxInput description={scope.description} key={scope.id}
              label={scope.title} semanticLabel={scope.title} onChanged={deciding ? null : (value) => props.tick(scope.id, value)}
              value={props.ticked.includes(scope.id)} />)}
          </CatchStack>
        </CatchGroundCard> : null}
        {scopes.length < connection.scopes.length ? <CatchText as="p" tone="secondary" variant="body-small">
          {scopes.length ? copy.ownerOnly : `${copy.ownerOnly} ${copy.nothingToAllow}`}
        </CatchText> : null}
      </CatchSection>
      <CatchStack gap={4}>
        <CatchText as="p" tone="secondary" variant="body-small">{copy.actsAsYou}</CatchText>
        <CatchText as="p" tone="secondary" variant="body-small">{copy.providerTerms}</CatchText>
        <CatchText as="p" tone="secondary" variant="body-small">{copy.missingFeatures}</CatchText>
      </CatchStack>
      <CatchStack direction="row" gap={8} wrap>
        <CatchButton label={copy.allow} onPressed={props.canAllow ? props.allow : null} size="md"
          status={deciding === "approve" ? "loading" : "idle"} variant="primary" />
        <CancelButton {...props} />
      </CatchStack>
    </>
  );
}
