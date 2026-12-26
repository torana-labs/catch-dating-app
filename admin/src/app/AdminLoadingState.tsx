import {CatchAdminEntryLayout, CatchLoadingIndicator, CatchPaneLayout, CatchSkeleton, CatchStack} from "@catch/web-ui";
import {AdminLoadingRows} from "../shared/ui/AdminLoadingRows";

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

/** An area's loading state inside the shell: its heading and rows as grey shapes. */
export function AdminFeatureLoadingState({label}: {label: string}) {
  return (
    <CatchPaneLayout pattern="reading" main={(
      <CatchStack gap={32}>
        <CatchSkeleton height={28} shape="box" width={180} />
        <AdminLoadingRows label={label} />
      </CatchStack>
    )} />
  );
}
