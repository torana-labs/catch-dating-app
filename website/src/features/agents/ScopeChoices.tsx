import {CatchCheckboxInput, CatchStack} from "@catch/web-ui";
import type {AgentScope} from "./agentsModel";

/** What an agent may do, one checkbox each, in the server's words. */
export function ScopeChoices({scopes, ticked, tick, disabled}: {
  scopes: readonly AgentScope[]; ticked: readonly string[]; tick: (scopeId: string, ticked: boolean) => void; disabled: boolean;
}) {
  return (
    <CatchStack gap={16}>
      {scopes.map((scope) => <CatchCheckboxInput description={scope.description} key={scope.id} label={scope.title}
        onChanged={disabled ? null : (value) => tick(scope.id, value)} semanticLabel={scope.title}
        value={ticked.includes(scope.id)} />)}
    </CatchStack>
  );
}
