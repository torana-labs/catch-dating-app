import {installCatchPhoneChecks} from "./catchPhone";
import {catchPhoneLibraryChecks} from "./catchPhoneLibrary";

/** Has the full number check in from the start, for an entry that shows stored numbers before a phone field is touched. */
export function installCatchPhoneLibrary(): void {
  installCatchPhoneChecks(catchPhoneLibraryChecks);
}
