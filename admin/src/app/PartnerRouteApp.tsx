import {brand} from "@catch/brand";
import {CatchAdminEntryLayout, CatchButton, CatchNotice, CatchPhoneCodeStep, CatchText} from "@catch/web-ui";
import {lazy, Suspense, useEffect, useRef, useState} from "react";
import {signInWithGoogleAdmin, signOutAdmin} from "../shared/api/firebase";
import {errorText} from "../shared/errors/errorText";
import {useAdminPhoneCode} from "./useAdminPhoneCode";
import {useAdminSession} from "./useAdminSession";
import {AdminQueryProvider} from "../shared/query/queryClient";
import {AdminPendingOperationProvider} from "../shared/pendingOperation";
import {AdminPageLoadingState} from "./AdminLoadingState";
import {phoneFieldCopy} from "@catch/web-data/phone";
const PartnerWorkspaceScreen = lazy(() => import("../features/partners/ui/PartnerWorkspaceScreen")
  .then((m) => ({default: m.PartnerWorkspaceScreen})));

export function PartnerRouteApp() {
  const session = useAdminSession("live");
  // No user yet is not the same as signed out: sign-in waits for Firebase's answer.
  if (!session.resolved) return <AdminPageLoadingState label="Loading partner workspace" />;
  if (!session.user) return <PartnerSignIn error={session.error} />;
  return <AdminQueryProvider sessionKey={`partner:${session.user.uid}:${session.epoch}`} isCurrentSession={session.isCurrent}>
    <AdminPendingOperationProvider><Suspense fallback={<AdminPageLoadingState label="Loading partner workspace" />}>
      <PartnerWorkspaceScreen actorUid={session.user.uid} isCurrentSession={session.isCurrent} onSignOut={() => {void signOutAdmin();}} />
    </Suspense></AdminPendingOperationProvider>
  </AdminQueryProvider>;
}

function PartnerSignIn({error: sessionError}: {error: string | null}) {
  const [error, setError] = useState<string | null>(null);
  const [pending, setPending] = useState(false);
  const phoneCode = useAdminPhoneCode();
  const mounted = useRef(false);
  const busy = useRef(false);
  useEffect(() => {
    mounted.current = true;
    return () => {mounted.current = false;};
  }, []);
  const run = async (action: () => Promise<void>) => {
    if (busy.current) return;
    busy.current = true; setPending(true); setError(null);
    try {await action();}
    catch (e) {
      if (mounted.current) setError(errorText(e, "You were not signed in. Try again."));
    } finally {
      busy.current = false;
      if (mounted.current) setPending(false);
    }
  };
  const busyNow = pending || phoneCode.field.pending;
  return <CatchAdminEntryLayout>
    <CatchText as="h1" variant="title-top-bar">{brand.name} referral partners</CatchText>
    <CatchText tone="secondary" as="p" variant="body-small">Sign in to nominate organizers and review assigned leads.</CatchText>
    {error ?? sessionError ? <CatchNotice body={error ?? sessionError ?? ""} recipe="inline" tone="danger" /> : null}
    <CatchPhoneCodeStep {...phoneCode.field} fieldCopy={phoneFieldCopy} pending={busyNow} />
    <CatchButton fill label="Sign in with Google" onPressed={busyNow ? null : () => {
      phoneCode.reset(); void run(signInWithGoogleAdmin);
    }} size="md" variant="secondary" />
  </CatchAdminEntryLayout>;
}
