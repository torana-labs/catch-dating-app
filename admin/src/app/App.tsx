import {brand} from "@catch/brand";
import {
  CatchAdminEntryLayout,
  CatchButton,
  CatchField,
  CatchForm,
  CatchIcon,
  CatchNotice,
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
import {adminPhoneFieldCopy} from "../shared/ui/phoneFieldCopy";
import {submitForm} from "../shared/ui/submitForm";

const AdminShellFrame = lazy(() => import("./AdminShellFrame").then((m) => ({default: m.AdminShellFrame})));
const PartnerRouteApp = lazy(() => import("./PartnerRouteApp").then((m) => ({default: m.PartnerRouteApp})));
const OperatorSessionRoute = lazy(() => import("../features/operator-session/ui/OperatorSessionScreen").then((m) => ({default: m.OperatorSessionScreen})));

type PhoneSignInStage = "phone" | "code";

export function App() {
  const [router] = useState(() => createBrowserRouter([
    {
      path: "/operator-session",
      errorElement: <AdminRouteError />,
      element: <Suspense fallback={<AdminPageLoadingState label="Loading session handoff" />}>
        <OperatorSessionRoute />
      </Suspense>,
    },
    {
      path: "/partners/*",
      errorElement: <AdminRouteError />,
      element: <Suspense fallback={<AdminPageLoadingState label="Loading partner workspace" />}>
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
  const [phoneCode, setPhoneCode] = useState("");
  const [phoneNumber, setPhoneNumber] = useState("");
  const [phoneSignInStage, setPhoneSignInStage] =
    useState<PhoneSignInStage>("phone");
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
    if (window.confirm("Discard unsaved Marketing edits and leave Marketing?")) {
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
    if (user) {
      resetPhoneSignIn();
      setPhoneCode("");
      setPhoneNumber("");
      setPhoneSignInStage("phone");
    }
  }, [session.epoch, setError, setNotice, user]);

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

  const handleRequestPhoneCode = useCallback(async () => {
    // The field reports the number with its country's dialling code. The
    // check's country metadata loads here, off the initial bundle.
    const {catchPhoneE164} = await import("@catch/web-ui/phone");
    const normalizedPhoneNumber = catchPhoneE164(phoneNumber, "IN");
    if (!normalizedPhoneNumber) {
      setAuthError(
        "Enter a valid mobile number."
      );
      return;
    }
    setAuthError(null);
    setIsAuthActionPending(true);
    try {
      await requestPhoneSignInCode(normalizedPhoneNumber);
      setPhoneNumber(normalizedPhoneNumber);
      setPhoneCode("");
      setPhoneSignInStage("code");
    } catch (phoneSignInError) {
      setAuthError(
        phoneSignInError instanceof Error ?
          phoneSignInError.message :
          "Unable to send the phone verification code."
      );
    } finally {
      setIsAuthActionPending(false);
    }
  }, [phoneNumber]);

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

  const handleVerifyPhoneCode = useCallback(async () => {
    const normalizedCode = phoneCode.replace(/\s+/gu, "");
    if (!/^\d{6}$/u.test(normalizedCode)) {
      setAuthError("Enter the six-digit phone verification code.");
      return;
    }
    setAuthError(null);
    setIsAuthActionPending(true);
    try {
      await confirmPhoneSignInCode(normalizedCode);
      setPhoneCode("");
      setPhoneNumber("");
      setPhoneSignInStage("phone");
    } catch (phoneSignInError) {
      setAuthError(
        phoneSignInError instanceof Error ?
          phoneSignInError.message :
          "Unable to verify the phone code."
      );
    } finally {
      setIsAuthActionPending(false);
    }
  }, [phoneCode]);

  const handleResetPhoneSignIn = useCallback(() => {
    resetPhoneSignIn();
    setAuthError(null);
    setPhoneCode("");
    setPhoneSignInStage("phone");
  }, []);

  const handleSignOut = useCallback(async () => {
    setAuthError(null);
    setIsAuthActionPending(true);
    void clearSession();
    try {
      await signOutAdmin();
      setPhoneCode("");
      setPhoneNumber("");
      setPhoneSignInStage("phone");
      setNotice(null);
      setError(null);
    } catch (signOutError) {
      setAuthError(
        signOutError instanceof Error ?
          signOutError.message :
          "Unable to sign out."
      );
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
        phoneCode={phoneCode}
        phoneNumber={phoneNumber}
        phoneSignInStage={phoneSignInStage}
        onPhoneCodeChange={setPhoneCode}
        onPhoneNumberChange={setPhoneNumber}
        onRequestPhoneCode={() => void handleRequestPhoneCode()}
        onResetPhoneSignIn={handleResetPhoneSignIn}
        onVerifyPhoneCode={() => void handleVerifyPhoneCode()}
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
    <AdminPendingOperationProvider key={sessionKey}>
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

function SignInScreen({
  error,
  isSigningIn,
  onPhoneCodeChange,
  onPhoneNumberChange,
  onRequestPhoneCode,
  onResetPhoneSignIn,
  onVerifyPhoneCode,
  onGoogleSignIn,
  phoneCode,
  phoneNumber,
  phoneSignInStage,
}: {
  error: string | null;
  isSigningIn: boolean;
  onPhoneCodeChange: (value: string) => void;
  onPhoneNumberChange: (value: string) => void;
  onRequestPhoneCode: () => void;
  onResetPhoneSignIn: () => void;
  onVerifyPhoneCode: () => void;
  onGoogleSignIn: () => void;
  phoneCode: string;
  phoneNumber: string;
  phoneSignInStage: PhoneSignInStage;
}) {
  const handlePhoneSubmit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (phoneSignInStage === "phone") {
      onRequestPhoneCode();
    } else {
      onVerifyPhoneCode();
    }
  };

  return (
    <CatchAdminEntryLayout>
      <CatchText as="h1" variant="title-top-bar">{brand.adminName}</CatchText>
      <CatchText tone="secondary" as="p" variant="body-small">Internal admin access requires Firebase Auth and an admin claim.</CatchText>
      {error ? <CatchNotice body={error} recipe="inline" tone="danger" /> : null}
      <CatchButton
        fill
        label="Sign in with Google"
        onPressed={isSigningIn ? null : onGoogleSignIn}
        size="md"
        variant="secondary"
      />
      <CatchForm onSubmit={handlePhoneSubmit}>
        <CatchStack gap={16}>
          {phoneSignInStage === "phone" ? (
            <CatchField
              recipe="phone"
              copy={adminPhoneFieldCopy}
              countryCode="IN"
              inputMode={isSigningIn ? "inactive" : "editable"}
              title="Phone number"
              name="phone"
              onChanged={onPhoneNumberChange}
              inputHint="90000 00000"
              value={phoneNumber}
            />
          ) : (
            <>
              <CatchText as="p" tone="secondary" variant="body-small">
                Verification code sent to {phoneNumber}.
              </CatchText>
              <CatchField
                recipe="input"
                autoComplete="one-time-code"
                inputMode={isSigningIn ? "inactive" : "editable"}
                title="Verification code"
                maxLength={6}
                name="verification-code"
                onChanged={onPhoneCodeChange}
                inputHint="000000"
                value={phoneCode}
                keyboardType="number"
              />
            </>
          )}
          <CatchButton
            fill
            label={phoneSignInStage === "phone" ?
              (isSigningIn ? "Sending code" : "Send verification code") :
              (isSigningIn ? "Verifying" : "Verify and sign in")}
            onPressed={isSigningIn ? null : submitForm}
            size="md"
            type="submit"
          />
          {phoneSignInStage === "code" ? (
            <CatchButton
              fill
              label="Use another phone"
              onPressed={isSigningIn ? null : onResetPhoneSignIn}
              size="md"
              variant="secondary"
            />
          ) : null}
        </CatchStack>
      </CatchForm>
      <CatchStack id="admin-phone-recaptcha" />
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
      <CatchText as="h1" variant="title-top-bar">Admin claim required</CatchText>
      <CatchText tone="secondary" as="p" variant="body-small">
        {email} is signed in, but this Firebase session does not include
        the {brand.name} admin claim.
      </CatchText>
      <CatchNotice
        body="Ask an admin owner to assign a role, then refresh claims."
        icon={<CatchIcon name="locked" size={20} />}
        recipe="inline"
        tone="neutral"
      />
      {error ? <CatchNotice body={error} recipe="inline" tone="danger" /> : null}
      <CatchStack gap={12}>
        <CatchButton
          fill
          label={isPending ? "Refreshing" : "Refresh claims"}
          onPressed={isPending ? null : onRefreshClaims}
          size="md"
        />
        <CatchButton fill label="Sign out" onPressed={isPending ? null : onSignOut} size="md" variant="secondary" />
      </CatchStack>
    </CatchAdminEntryLayout>
  );
}
