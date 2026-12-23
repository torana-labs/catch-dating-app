import {CatchLoadingIndicator} from "@catch/web-ui";
import type {ReactNode} from "react";
import {AdminSignInScreen, EmptyState} from "../shared/ui/AdminPrimitives";

/**
 * The whole page while there is no shell to show yet: restoring the session,
 * reading its roles and loading the shell. One bare indicator for all of them,
 * so opening Admin never looks like a sign-in page on the way.
 */
export function AdminPageLoadingState({label}: {label: string}) {
  return (
    <AdminSignInScreen aria-busy="true">
      <CatchLoadingIndicator label={label} />
    </AdminSignInScreen>
  );
}

/** An area's loading state inside the shell. */
export function AdminFeatureLoadingState({
  label,
}: {
  label: ReactNode;
}) {
  return (
    <EmptyState
      variant="marketing"
      icon={<CatchLoadingIndicator recipe="inline" size={18} />}
    >
      {label}...
    </EmptyState>
  );
}
