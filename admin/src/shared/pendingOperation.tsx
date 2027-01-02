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

type OperationToken = symbol;

type AdminPendingOperationContextValue = {
  beginOperation: () => OperationToken | null;
  endOperation: (token: OperationToken) => void;
  operationPending: boolean;
};

const AdminPendingOperationContext =
  createContext<AdminPendingOperationContextValue | null>(null);

/**
 * One change saves at a time. A second one started meanwhile is refused, and `onRefused`
 * runs once the first is done, after what that one says, so that nothing is dropped without a word.
 */
export function AdminPendingOperationProvider({children, onRefused}: {children: ReactNode; onRefused?: () => void}) {
  const activeOperation = useRef<OperationToken | null>(null);
  const refused = useRef(false);
  const [operationPending, setOperationPending] = useState(false);

  const beginOperation = useCallback(() => {
    refused.current = Boolean(activeOperation.current);
    if (activeOperation.current) return null;
    const token = Symbol("admin-operation");
    activeOperation.current = token;
    setOperationPending(true);
    return token;
  }, []);

  const endOperation = useCallback((token: OperationToken) => {
    if (activeOperation.current !== token) return;
    activeOperation.current = null;
    setOperationPending(false);
    if (refused.current) {
      refused.current = false;
      onRefused?.();
    }
  }, [onRefused]);

  useEffect(() => {
    if (!operationPending) return undefined;
    const handleBeforeUnload = (event: BeforeUnloadEvent) => {
      event.preventDefault();
      event.returnValue = "";
    };
    window.addEventListener("beforeunload", handleBeforeUnload);
    return () => {
      window.removeEventListener("beforeunload", handleBeforeUnload);
    };
  }, [operationPending]);

  const value = useMemo(
    () => ({beginOperation, endOperation, operationPending}),
    [beginOperation, endOperation, operationPending]
  );

  return (
    <AdminPendingOperationContext.Provider value={value}>
      {children}
    </AdminPendingOperationContext.Provider>
  );
}

export function useAdminPendingOperationGuard() {
  const context = useContext(AdminPendingOperationContext);
  const contextBeginOperation = context?.beginOperation;
  const contextEndOperation = context?.endOperation;
  const localOperation = useRef<OperationToken | null>(null);

  const beginOperation = useCallback(() => {
    if (contextBeginOperation) return contextBeginOperation();
    if (localOperation.current) return null;
    const token = Symbol("local-admin-operation");
    localOperation.current = token;
    return token;
  }, [contextBeginOperation]);

  const endOperation = useCallback((token: OperationToken) => {
    if (contextEndOperation) {
      contextEndOperation(token);
      return;
    }
    if (localOperation.current === token) localOperation.current = null;
  }, [contextEndOperation]);

  return {beginOperation, endOperation};
}

export function useAdminOperationPending() {
  return useContext(AdminPendingOperationContext)?.operationPending ?? false;
}
