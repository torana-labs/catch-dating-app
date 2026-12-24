import {CatchAdminEntryLayout, CatchLoadingIndicator, CatchStack, CatchText} from "@catch/web-ui";

/**
 * The whole page while there is no shell to show yet: restoring the session,
 * reading its roles and loading the shell. One bare indicator for all of them,
 * so opening Admin never looks like a sign-in page on the way.
 */
export function AdminPageLoadingState({label}: {label: string}) {
  return (
    <CatchAdminEntryLayout busy>
      <CatchLoadingIndicator label={label} />
    </CatchAdminEntryLayout>
  );
}

/** An area's loading state inside the shell. */
export function AdminFeatureLoadingState({label}: {label: string}) {
  return (
    <CatchStack align="center" direction="row" gap={8}>
      <CatchLoadingIndicator recipe="inline" size={18} />
      <CatchText tone="secondary" variant="body-small">{label}...</CatchText>
    </CatchStack>
  );
}
