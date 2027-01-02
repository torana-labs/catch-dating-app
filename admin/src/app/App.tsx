import {brand} from "@catch/brand";
import {
  CatchAdminEntryLayout,
  CatchButton,
  CatchIcon,
  CatchNotice,
  CatchPhoneCodeStep,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {
  lazy,
  Suspense,
  type FormEvent,
  useCallback,
  useEffect,
  useMemo,
  useState,
} from "react";
import {
  createBrowserRouter,
  RouterProvider,
  useBlocker,
  useLocation,
  useNavigate,
} from "react-router";
import {useAdminPhoneCode} from "./useAdminPhoneCode";
import {errorText} from "../shared/errors/errorText";
import {AdminRouteError} from "./AdminRouteError";
import {AdminPageLoadingState} from "./AdminLoadingState";
import {
  confirmPhoneSignInCode,
  requestPhoneSignInCode,
  resetPhoneSignIn,
  signInWithGoogleAdmin,
  signOutAdmin,
} from "../shared/api/firebase";
import {firebaseApp} from "../shared/api/firebaseCore";
import {
  adminPathForNav,
  adminRoutes,
  adminSections,
  resolveAdminRoute,
  type AdminNavId,
} from "./adminRoutes";
import {adminAreaRoles, adminNavigation} from "./adminAccess";
import {adminJobFor, adminJobLabels} from "./adminJobs";
import {useAdminSession} from "./useAdminSession";
import {AdminQueryProvider} from "../shared/query/queryClient";
import {dataMode} from "../shared/api/dataMode";
import type {AdminRoleClaim} from "../shared/types/adminTypes";
import {AdminPendingOperationProvider} from "../shared/pendingOperation";
import {phoneFieldCopy} from "@catch/web-data/phone";

const AdminShellFrame = lazy(() => import("./AdminShellFrame").then((m) => ({default: m.AdminShellFrame})));
const PartnerRouteApp = lazy(() => import("./PartnerRouteApp").then((m) => ({default: m.PartnerRouteApp})));
const OperatorSessionRoute = lazy(() => import("../features/operator-session/ui/OperatorSessionScreen").then((m) => ({default: m.OperatorSessionScreen})));

export function App() {
  const [router] = useState(() => createBrowserRouter([
    {
      path: "/operator-session",
      errorElement: <AdminRouteError />,
      element: <Suspense fallback={<AdminPageLoadingState label="Loading" />}>
        <OperatorSessionRoute />
      </Suspense>,
    },
    {
      path: "/partners/*",
      errorElement: <AdminRouteError />,
      element: <Suspense fallback={<AdminPageLoadingState label="Loading your page" />}>
        <PartnerRouteApp />
      </Suspense>,
    },
    ...adminRoutes.map((route) => ({...route, element: <AdminRouteApp />, errorElement: <AdminRouteError />})),
  ]));
  return <RouterProvider router={router} />;
}

// Async controller continuations may outlive their query provider. Their old
// feedback callbacks must not display private identifiers in a newer session.
function useSessionFeedback({epoch, isCurrent}: ReturnType<typeof useAdminSession>) {
  const [feedback, setFeedback] = useState<{
    epoch: number;
    error: string | null;
    notice: string | null;
  }>({epoch, error: null, notice: null});
  const setError = useCallback((error: string | null) => {
    if (!isCurrent()) return;
    setFeedback((current) => ({
      epoch, error, notice: current.epoch === epoch ? current.notice : null,
    }));
  }, [epoch, isCurrent]);
  const setNotice = useCallback((notice: string | null) => {
    if (!isCurrent()) return;
    setFeedback((current) => ({
      epoch, notice, error: current.epoch === epoch ? current.error : null,
    }));
  }, [epoch, isCurrent]);
  return {
    error: feedback.epoch === epoch ? feedback.error : null,
    notice: feedback.epoch === epoch ? feedback.notice : null,
    setError,
    setNotice,
  };
}

function AdminRouteApp() {
  const mode = dataMode();
  const location = useLocation();
  const navigate = useNavigate();
  const adminEnvironment = String(
    import.meta.env.VITE_ADMIN_FIREBASE_ENV ?? "dev"
  );

  const [authError, setAuthError] = useState<string | null>(null);
  const [isAuthActionPending, setIsAuthActionPending] = useState(false);
  const session = useAdminSession(mode);
  const {error, notice, setError, setNotice} = useSessionFeedback(session);
  const {user, roles: adminRoles, resolved: rolesResolved, clearSession, refreshClaims} = session;
  // Sample data previews another job's navigation with ?as=sales or ?as=ops.
  const [jobSearch] = useState(location.search);
  const job = adminJobFor(adminRoles, mode, jobSearch);
  const [marketingDirty, setMarketingDirty] = useState(false);
  const blocker = useBlocker(useCallback(({currentLocation, nextLocation}) =>
    marketingDirty &&
    resolveAdminRoute(currentLocation.pathname).nav === "marketing-ops" &&
    resolveAdminRoute(nextLocation.pathname).nav !== "marketing-ops",
  [marketingDirty]));

  useEffect(() => {
    if (blocker.state !== "blocked") return;
    if (window.confirm("Leave Marketing? Your unsaved edits will be lost.")) {
      blocker.proceed();
    } else {
      blocker.reset();
    }
  }, [blocker]);

  useEffect(() => {
    setError(null);
    setNotice(null);
    setMarketingDirty(false);
    setAuthError(null);
    if (user) resetPhoneSignIn();
  }, [session.epoch, setError, setNotice, user]);

  const tellRefused = useCallback(() =>
    setError("Your other change wasn't saved, because something else was still saving. Try it again."), [setError]);

  const canOpen = useCallback((nav: AdminNavId) =>
    mode === "sample" || hasAnyAdminRole(adminRoles, adminAreaRoles[nav]),
  [adminRoles, mode]);
  const visibleNavigation = useMemo(
    () => adminNavigation[job].filter((entry) => canOpen(entry.nav)),
    [canOpen, job]
  );
  const route = resolveAdminRoute(location.pathname);
  const routeNav = route.nav;
  // An area can be open without being in this job's navigation (an older page, a link).
  const routeNavOpen = routeNav !== null && canOpen(routeNav);
  const currentNav: AdminNavId = routeNavOpen && !route.redirect ?
    routeNav :
    route.redirect && routeNav !== null && canOpen(routeNav) ?
      routeNav :
      visibleNavigation[0]?.nav ?? "now";
  const canResolveNavigation = mode !== "live" ||
    (user !== null && rolesResolved && adminRoles.length > 0);
  // Commercial terms and payment routing are Admin Owner only.
  const canManageCommercialTerms = mode === "sample" ||
    hasAnyAdminRole(adminRoles, ["adminOwner"]);

  useEffect(() => {
    if (!canResolveNavigation) return;
    if (routeNav === currentNav && !route.redirect) return;
    // An old address goes where its redirect names, when the person may open that area.
    void navigate(route.redirect && routeNav === currentNav ? route.redirect : adminPathForNav(currentNav), {replace: true});
  }, [canResolveNavigation, currentNav, navigate, route.redirect, routeNav]);

  const handleGoogleSignIn = useCallback(async () => {
    setAuthError(null);
    setIsAuthActionPending(true);
    try {
      await signInWithGoogleAdmin();
    } catch {
      setAuthError("Unable to sign in with Google. Try again.");
    } finally {
      setIsAuthActionPending(false);
    }
  }, []);

  const handleSignOut = useCallback(async () => {
    setAuthError(null);
    setIsAuthActionPending(true);
    void clearSession();
    try {
      await signOutAdmin();
      setNotice(null);
      setError(null);
    } catch (signOutError) {
      setAuthError(errorText(signOutError, "You were not signed out. Try again."));
    } finally {
      setIsAuthActionPending(false);
    }
  }, [clearSession, setError, setNotice]);

  const handleRefreshAdminClaims = useCallback(async () => {
    setAuthError(null);
    await refreshClaims();
  }, [refreshClaims]);

  const pageTitle = (routeNav === currentNav ? route.title : undefined) ?? adminSections[currentNav].title;

  useEffect(() => {
    const nextTitle = mode === "live" && !user ?
      brand.adminName :
      `${pageTitle} — ${brand.adminName}`;
    document.title = nextTitle;
  }, [mode, pageTitle, user]);

  // No user yet is not the same as signed out: sign-in waits for Firebase's answer.
  if (mode === "live" && !rolesResolved) {
    return <AdminPageLoadingState label={`Loading ${brand.adminName}`} />;
  }
  if (mode === "live" && !user) {
    return (
      <SignInScreen
        error={authError ?? session.error}
        isSigningIn={isAuthActionPending}
        onGoogleSignIn={() => void handleGoogleSignIn()}
      />
    );
  }
  if (mode === "live" && user && adminRoles.length === 0) {
    return (
      <UnauthorizedAdminScreen
        email={user.email ?? user.uid}
        error={authError ?? session.error}
        isPending={isAuthActionPending}
        onRefreshClaims={() => void handleRefreshAdminClaims()}
        onSignOut={() => void handleSignOut()}
      />
    );
  }

  const sessionKey = JSON.stringify([mode, user?.uid, session.epoch]);
  return (
    <AdminPendingOperationProvider key={sessionKey} onRefused={tellRefused}>
    <AdminQueryProvider
      sessionKey={sessionKey}
      isCurrentSession={session.isCurrent}
    >
      <Suspense fallback={<AdminPageLoadingState label={`Loading ${brand.adminName}`} />}>
        <AdminShellFrame
          account={{
            userLabel: user?.displayName ?? user?.email ?? user?.phoneNumber ?? user?.uid ?? "Local preview",
            jobLabel: mode === "sample" ? `${adminJobLabels[job]} · sample data` : adminJobLabels[job],
            environment: adminEnvironment,
            isSigningOut: isAuthActionPending,
            onSignOut: mode === "live" ? () => void handleSignOut() : undefined,
          }}
          context={{
            route,
            location,
            navigate,
            mode,
            adminRoles,
            userUid: user?.uid ?? null,
            isSessionReady: mode === "sample" || (rolesResolved && adminRoles.length > 0),
            session: {sessionKey, isCurrent: session.isCurrent, projectId: firebaseApp.options.projectId ?? ""},
            canOpen,
            canManageCommercialTerms,
            setError,
            setNotice,
            setMarketingDirty,
          }}
          currentNav={currentNav}
          error={error}
          headerNote={mode === "sample" ? "Sample data" : `Live · ${adminEnvironment}`}
          navigation={visibleNavigation}
          notice={notice}
        />
      </Suspense>
    </AdminQueryProvider>
    </AdminPendingOperationProvider>
  );
}

function hasAnyAdminRole(
  roles: string[],
  allowedRoles: readonly AdminRoleClaim[]
): boolean {
  return allowedRoles.some((role) => roles.includes(role));
}

function SignInScreen({error, isSigningIn, onGoogleSignIn}: {
  error: string | null;
  isSigningIn: boolean;
  onGoogleSignIn: () => void;
}) {
  const phoneCode = useAdminPhoneCode();
  const pending = isSigningIn || phoneCode.field.pending;
  return (
    <CatchAdminEntryLayout>
      <CatchText as="h1" variant="title-top-bar">{brand.adminName}</CatchText>
      <CatchText tone="secondary" as="p" variant="body-small">For the team only. Sign in with the account the owner gave a job.</CatchText>
      {error ? <CatchNotice body={error} recipe="inline" tone="danger" /> : null}
      <CatchButton
        fill
        label="Sign in with Google"
        onPressed={pending ? null : () => {phoneCode.reset(); onGoogleSignIn();}}
        variant="secondary"
      />
      <CatchPhoneCodeStep {...phoneCode.field} fieldCopy={phoneFieldCopy} pending={pending} />
    </CatchAdminEntryLayout>
  );
}

function UnauthorizedAdminScreen({
  email,
  error,
  isPending,
  onRefreshClaims,
  onSignOut,
}: {
  email: string;
  error: string | null;
  isPending: boolean;
  onRefreshClaims: () => void;
  onSignOut: () => void;
}) {
  return (
    <CatchAdminEntryLayout>
      <CatchText as="h1" variant="title-top-bar">You can't open Admin yet</CatchText>
      <CatchText tone="secondary" as="p" variant="body-small">
        {email} is signed in, but has no job in {brand.name} Admin.
      </CatchText>
      <CatchNotice
        body="Ask the owner to give you a job, then check again."
        icon={<CatchIcon name="locked" size={20} />}
        recipe="inline"
        tone="neutral"
      />
      {error ? <CatchNotice body={error} recipe="inline" tone="danger" /> : null}
      <CatchStack gap={12}>
        <CatchButton
          fill
          label={isPending ? "Checking" : "Check again"}
          onPressed={isPending ? null : onRefreshClaims}
        />
        <CatchButton fill label="Sign out" onPressed={isPending ? null : onSignOut} variant="secondary" />
      </CatchStack>
    </CatchAdminEntryLayout>
  );
}
