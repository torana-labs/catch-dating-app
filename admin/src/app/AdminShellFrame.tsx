import {brand} from "@catch/brand";
import {
  CatchButton,
  CatchIcon,
  CatchNotice,
  CatchNoticeRegion,
  CatchStack,
  CatchTabBar,
  CatchText,
  CatchViewport,
  type CatchTabBarItem,
} from "@catch/web-ui";
import {Suspense} from "react";
import {AdminFeedbackProvider} from "../shared/feedback/AdminFeedbackContext";
import {useAdminOperationPending} from "../shared/pendingOperation";
import {LoadProblems} from "./LoadProblems";
import {AdminFeatureLoadingState} from "./AdminLoadingState";
import type {AdminNavigationEntry} from "./adminAccess";
import type {AdminAreaContext} from "./adminAreaKit";
import {adminAreas} from "./adminAreas";
import {adminPathForNav, type AdminNavId} from "./adminRoutes";

export interface AdminShellAccount {
  userLabel: string;
  jobLabel: string;
  environment: string;
  isSigningOut: boolean;
  onSignOut?: () => void;
}

/**
 * The signed-in Admin shell: the quiet register, the job's navigation and the current area.
 * Loaded after sign-in, so the sign-in page does not carry the navigation, icons or screens.
 */
export function AdminShellFrame({
  account,
  context,
  currentNav,
  error,
  headerNote,
  navigation,
  notice,
}: {
  account: AdminShellAccount;
  context: Omit<AdminAreaContext, "navigation" | "areaLabel">;
  currentNav: AdminNavId;
  error: string | null;
  headerNote: string;
  navigation: AdminNavigationEntry[];
  notice: string | null;
}) {
  // While an operation is saving, the navigation stays put, as the page's own controls do.
  const operationPending = useAdminOperationPending();
  const items: CatchTabBarItem[] = navigation.map(({nav, section, pinned, label}) => ({
    value: nav,
    label: label ?? adminAreas[nav].label,
    icon: adminAreas[nav].icon,
    href: adminPathForNav(nav),
    section,
    pinned,
  }));
  const go = (nav: AdminNavId) => {
    if (!operationPending) void context.navigate(adminPathForNav(nav));
  };
  const area = adminAreas[currentNav];
  const screen = (
    <Suspense fallback={<AdminFeatureLoadingState label={`Loading ${area.label}`} />}>
      {area.render({...context, navigation: items, areaLabel: (nav) => adminAreas[nav].label})}
    </Suspense>
  );
  return (
    <CatchViewport
      navigation={(
        <CatchTabBar
          active={navigation.some((entry) => entry.nav === currentNav) ? currentNav :
            navigation.find((entry) => entry.alsoActive?.includes(currentNav))?.nav ?? currentNav}
          footer={<AccountFooter account={account} />}
          header={{title: brand.adminName, note: headerNote}}
          items={items}
          label="Admin"
          more={{href: adminPathForNav("more"), onPressed: () => go("more")}}
          onChanged={(nav) => go(nav as AdminNavId)}
        />
      )}
      overlay={(
        <ActionResults
          error={error}
          notice={notice}
          onDismissError={() => context.setError(null)}
          onDismissNotice={() => context.setNotice(null)}
        />
      )}
      register="quiet"
    >
      <AdminFeedbackProvider onError={context.setError} onNotice={context.setNotice}>
        <LoadProblems />
        {screen}
      </AdminFeedbackProvider>
    </CatchViewport>
  );
}

/**
 * What the last action did. It stays in view above the bottom edge wherever
 * the page is scrolled to, until it is dismissed or the next action replaces it.
 */
function ActionResults({error, notice, onDismissError, onDismissNotice}: {
  error: string | null;
  notice: string | null;
  onDismissError: () => void;
  onDismissNotice: () => void;
}) {
  return (
    <CatchNoticeRegion label="Results">
      {error ? <CatchNotice dismissLabel="Dismiss" notice={{icon: <CatchIcon name="error" size={20} />, id: "error", title: error, tone: "danger"}} onDismiss={onDismissError} /> : null}
      {notice ? <CatchNotice dismissLabel="Dismiss" notice={{icon: <CatchIcon name="success" size={20} />, id: "notice", title: notice, tone: "success"}} onDismiss={onDismissNotice} /> : null}
    </CatchNoticeRegion>
  );
}

/** Who is signed in, their job and the environment, with sign-out on live data. */
function AccountFooter({account}: {account: AdminShellAccount}) {
  return (
    <CatchStack gap={8}>
      <CatchText as="p" variant="label-action">{account.userLabel}</CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">{account.jobLabel} · {account.environment}</CatchText>
      {account.onSignOut ? (
        <CatchButton
          label={account.isSigningOut ? "Signing out" : "Sign out"}
          onPressed={account.isSigningOut ? null : account.onSignOut}
          size="sm"
          variant="quiet"
        />
      ) : null}
    </CatchStack>
  );
}
