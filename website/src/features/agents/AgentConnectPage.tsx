import {
  CatchButton,
  CatchCheckboxInput,
  CatchChoiceInput,
  CatchFlowLayout,
  CatchGroundCard,
  CatchLoadingIndicator,
  CatchRoot,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {interpolateContent as fill} from "@content/interpolate";
import {agentConnectCopy as copy} from "../../content/agents";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../shared/site";
import {SignInButton} from "../account/SignInSheet";
import {agentName, organizerName, requestLead, requestTitle, type AgentConnection} from "./agentsModel";
import {useAgentConnectController, type AgentConnectController} from "./useAgentConnectController";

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
  case "noOrganizers": return {title: copy.noOrganizers.title, lead: copy.noOrganizers.message};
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
          {phase === "noOrganizers" ? <CatchStack direction="row" gap={8} wrap>
            <CatchButton href="/host/" label={copy.noOrganizers.action} size="md" variant="primary" />
            <CancelButton {...props} />
          </CatchStack> : null}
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

function CancelButton({cancel, deciding}: AgentConnectController) {
  return <CatchButton label={copy.cancel} onPressed={deciding ? null : cancel} size="md"
    status={deciding === "deny" ? "loading" : "idle"} variant="secondary" />;
}

/** The organizer when there is a choice, the scopes to tick, and the answer. */
function RequestSections(props: AgentConnectController & {connection: AgentConnection}) {
  const {connection, organizer, ticked, deciding} = props;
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
        <CatchGroundCard>
          <CatchStack gap={16}>
            {connection.scopes.map((scope) => <CatchCheckboxInput description={scope.description} key={scope.id}
              label={scope.title} semanticLabel={scope.title} onChanged={deciding ? null : (value) => props.tick(scope.id, value)}
              value={ticked.includes(scope.id)} />)}
          </CatchStack>
        </CatchGroundCard>
      </CatchSection>
      <CatchStack gap={4}>
        <CatchText as="p" tone="secondary" variant="body-small">{copy.actsAsYou}</CatchText>
        <CatchText as="p" tone="secondary" variant="body-small">{copy.providerTerms}</CatchText>
      </CatchStack>
      <CatchStack direction="row" gap={8} wrap>
        <CatchButton label={copy.allow} onPressed={props.canAllow ? props.allow : null} size="md"
          status={deciding === "approve" ? "loading" : "idle"} variant="primary" />
        <CancelButton {...props} />
      </CatchStack>
    </>
  );
}
