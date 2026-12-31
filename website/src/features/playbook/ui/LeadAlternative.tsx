import {CatchPageTabBar, CatchStack} from "@catch/web-ui";
import dynamic from "next/dynamic";
import {useState, type ReactNode} from "react";
import {playbookCopy} from "../../../content/playbook/playbookCopy";
import type {PlaybookSectionOf} from "../../../content/playbook/playbookContract";

type PlaybookAlternative = NonNullable<PlaybookSectionOf<"split">["alternative"]>;

const LastEventReport = dynamic(() => import("../../marketing/ui/LastEventReport").then((module) => module.LastEventReport));

/**
 * Two ways to do the same thing in one place: a band's lead form and its
 * `alternative`, such as Reports' export upload and "Enter three numbers",
 * behind a switch. The form comes first. Both stay mounted, so switching never
 * loses a file, an answer or a step already taken. Without a form (its command
 * is not ready) the alternative stands alone.
 */
export function LeadAlternative({alternative, form}: {alternative: PlaybookAlternative; form: ReactNode}) {
  const [shown, setShown] = useState<"form" | "alternative">("form");
  const labels = Object.fromEntries((alternative.labels ?? []).map((label) => [label.key, label.text]));
  const second = <LastEventReport labels={labels} lead={alternative.lead} />;
  if (!form) return second;
  return (
    <CatchStack gap={16}>
      <CatchPageTabBar fill label={playbookCopy.tabsLabel} onChanged={(value) => setShown(value === "alternative" ? "alternative" : "form")}
        options={[{value: "form", label: alternative.formLabel}, {value: "alternative", label: alternative.label}]} selected={shown} />
      <CatchStack aria-label={alternative.formLabel} hidden={shown !== "form"} role="tabpanel">{form}</CatchStack>
      <CatchStack aria-label={alternative.label} hidden={shown !== "alternative"} role="tabpanel">{second}</CatchStack>
    </CatchStack>
  );
}
