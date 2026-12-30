import {brand} from "@catch/brand";
import {
  CatchButton,
  CatchChoiceTile,
  CatchEmptyState,
  CatchField,
  CatchStack,
  CatchIndexRow,
  CatchSheet,
  CatchText,
  CatchWorkspaceHeader,
} from "@catch/web-ui";
import {useState} from "react";
import {jobOf, jobTitle, TEAM_JOBS} from "../model/teamJobs";
import type {TeamController} from "../controllers/useTeamController";

/**
 * Settings → Team and roles (board AdminSettingsTeam): who has an Admin job
 * and what each job can do. Change opens a sheet to pick the job with a
 * review note; Invite opens someone by their Catch user id.
 */
export function TeamSettingsWorkspace({
  onClosePerson,
  onOpenPerson,
  team,
}: {
  onClosePerson: () => void;
  onOpenPerson: (uid: string) => void;
  team: TeamController;
}) {
  const [inviteUid, setInviteUid] = useState("");
  const person = team.selected;
  const name = person?.displayName ?? person?.email ?? person?.targetUid ??
    "";
  return (
    <>
      <CatchWorkspaceHeader kicker="Settings" title="Team and roles" />
      <CatchStack gap={28}>
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-row">
            {team.loadState === "ready" ? `People · ${team.members.length}` : "People"}
          </CatchText>
          {team.loadState === "loading" ? (
            <CatchText as="p" tone="secondary" variant="body-small">
              Loading the team
            </CatchText>
          ) : team.loadState === "error" ? (
            <CatchEmptyState
              actions={<CatchButton label="Try again"
                onPressed={team.retry ?? null} size="sm" variant="secondary" />}
              title="The team could not be loaded"
            />
          ) : team.members.map((member) => (
            <CatchIndexRow
              key={member.targetUid}
              onTap={() => onOpenPerson(member.targetUid)}
              subtitle={[jobTitle(jobOf(member.roles)), member.email]
                .filter(Boolean).join(" · ")}
              title={member.displayName ?? member.email ?? member.targetUid}
              trailing={<CatchText as="span" tone="secondary"
                variant="body-small">Change</CatchText>}
            />
          ))}
        </CatchStack>
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-row">Invite someone</CatchText>
          <CatchField
            helperText={`Their ${brand.name} user id. They sign in with their own phone.`}
            onChanged={setInviteUid}
            recipe="input"
            title="User id"
            value={inviteUid}
          />
          <CatchButton
            label="Choose their job"
            onPressed={inviteUid.trim() ?
              () => onOpenPerson(inviteUid.trim()) : null}
            size="sm"
            variant="secondary"
          />
        </CatchStack>
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-row">
            What each role can do
          </CatchText>
          {TEAM_JOBS.filter((job) => job.job !== "none").map((job) => (
            <CatchIndexRow key={job.job} subtitle={job.subtitle}
              title={job.title} />
          ))}
        </CatchStack>
      </CatchStack>
      <CatchSheet
        footer={
          <CatchButton
            label={team.isSaving ? "Saving" : "Save role change"}
            onPressed={team.isSaving || team.validationIssue ? null :
              () => void team.save()}
          />
        }
        onClose={onClosePerson}
        open={team.selectedUid !== null}
        recipe="standard"
        subtitle={person?.email ?? team.selectedUid ?? undefined}
        title={person ? `${name}'s job` : team.personFailed ? "This person couldn't be opened" : "Loading"}
      >
        {team.personFailed ? (
          <CatchText as="p" tone="secondary" variant="body-small">
            Check the user id and try again.
          </CatchText>
        ) : null}
        <CatchStack gap={28}>
          <CatchStack gap={12}>
            {TEAM_JOBS.map((job) => (
              <CatchChoiceTile
                key={job.job}
                onTap={person ? () => team.setJob(job.job) : null}
                selected={team.job === job.job}
                subtitle={job.subtitle}
                title={job.title}
              />
            ))}
          </CatchStack>
          <CatchField
            maxLength={1000}
            maxLines={3}
            onChanged={team.setNote}
            recipe="input"
            title="Review note"
            value={team.note}
          />
          {team.validationIssue && team.note ? (
            <CatchText as="p" tone="danger" variant="body-meta">
              {team.validationIssue}
            </CatchText>
          ) : null}
        </CatchStack>
      </CatchSheet>
    </>
  );
}
