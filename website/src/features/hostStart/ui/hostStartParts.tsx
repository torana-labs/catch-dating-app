import {CatchButton, CatchStack, CatchText} from "@catch/web-ui";
import type {ReactNode} from "react";
import {hostStartCopy as copy, hostStartFormatLabel, hostStartFormats, type HostStartFormat} from "@content/hostStart";
import {CatchField} from "@catch/web-ui";
import {hostStartProblemLines} from "../controllers/useHostSignUpController";
import type {HostStartError} from "../model/hostStartClient";

/** A step's heading and its line, read out when the step changes. */
export function stepHead(title: string, lead?: string): ReactNode {
  return (
    <CatchStack aria-live="polite" gap={4} role="status">
      <CatchText as="h3" variant="display-xs">{title}</CatchText>
      {lead ? <CatchText as="p" tone="secondary" variant="body">{lead}</CatchText> : null}
    </CatchStack>
  );
}

/** Why a step stopped, with a way to try it again when pressing the step's own button isn't one. */
export function stepFailure(failure: HostStartError | null, retry?: () => void): ReactNode {
  if (!failure) return null;
  return (
    <CatchStack align="start" gap={8}>
      <CatchStack gap={4} role="alert">
        {hostStartProblemLines(failure).map((line) => <CatchText as="p" key={line} tone="danger" variant="body-small">{line}</CatchText>)}
      </CatchStack>
      {retry ? <CatchButton label={copy.problem.retry} onPressed={retry} size="md" variant="secondary" /> : null}
    </CatchStack>
  );
}

/** What the host runs, by the activity it saves. */
export function formatField({value, onChanged, required, busy, title}: {
  value: HostStartFormat | null; onChanged: (value: HostStartFormat | null) => void; required: boolean; busy: boolean; title: string;
}): ReactNode {
  return (
    <CatchField<HostStartFormat> errorText={required ? copy.details.formatRequired : null} hintText={copy.details.formatHint}
      inputMode={busy ? "inactive" : "editable"} itemLabelBuilder={hostStartFormatLabel} labelMode="visible" onChanged={onChanged}
      recipe="select" required title={title} value={value} values={hostStartFormats} />
  );
}
