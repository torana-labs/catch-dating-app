import {CatchFormLockContext} from "@catch/web-ui";
import {
  createContext,
  type ReactNode,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
} from "react";

type PendingRequestContextValue = {
  navigationBlocked: boolean;
  registerPendingRequest: () => () => void;
};

const PendingRequestContext = createContext<PendingRequestContextValue>({
  navigationBlocked: false,
  registerPendingRequest: () => () => undefined,
});

export function PendingRequestProvider({children}: {children: ReactNode}) {
  const [activeRequestCount, setActiveRequestCount] = useState(0);
  // Read when the browser is about to leave, which can be before React has drawn the release.
  const active = useRef(0);
  const registerPendingRequest = useCallback(() => {
    let registered = true;
    active.current += 1;
    setActiveRequestCount(active.current);
    return () => {
      if (!registered) return;
      registered = false;
      active.current -= 1;
      setActiveRequestCount(active.current);
    };
  }, []);
  const navigationBlocked = activeRequestCount > 0;

  useEffect(() => {
    if (!navigationBlocked) return undefined;
    const handleBeforeUnload = (event: BeforeUnloadEvent) => {
      if (active.current === 0) return;
      event.preventDefault();
      event.returnValue = "";
    };
    window.addEventListener("beforeunload", handleBeforeUnload);
    return () => {
      window.removeEventListener("beforeunload", handleBeforeUnload);
    };
  }, [navigationBlocked]);

  const value = useMemo(
    () => ({navigationBlocked, registerPendingRequest}),
    [navigationBlocked, registerPendingRequest]
  );

  return (
    <PendingRequestContext.Provider value={value}>
      <CatchFormLockContext.Provider value={navigationBlocked}>{children}</CatchFormLockContext.Provider>
    </PendingRequestContext.Provider>
  );
}

/**
 * Runs one request that books, pays, cancels or sends something, and keeps the
 * visitor on the page until our server has answered. It lets go before the
 * caller continues, so the hand-off to a payment page is never questioned.
 */
export function useGuardedRequest() {
  const {registerPendingRequest} = useContext(PendingRequestContext);
  return useCallback(async <Result,>(request: () => Promise<Result>): Promise<Result> => {
    const release = registerPendingRequest();
    try {
      return await request();
    } finally {
      release();
    }
  }, [registerPendingRequest]);
}

export function usePendingRequestNavigationBlocked() {
  return useContext(PendingRequestContext).navigationBlocked;
}
