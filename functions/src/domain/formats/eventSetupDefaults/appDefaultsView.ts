import type {
  EventSetupPreferences,
  ManagerEventSetupDefaults,
} from "./service";

/**
 * The preferences the Host app reads: every key but collectionMethods, plus
 * the deprecated reusablePaymentPage that published Host apps still show.
 */
export type AppEventSetupPreferences =
  Omit<EventSetupPreferences, "collectionMethods"> & {
    reusablePaymentPage?: {url: string; reusableForEvents: true};
  };

/** The defaults projection as it leaves the server for the Host app. */
export type AppManagerEventSetupDefaults =
  Omit<ManagerEventSetupDefaults, "preferences"> & {
    preferences: AppEventSetupPreferences;
  };

/**
 * A copy of the defaults projection without `preferences.collectionMethods`,
 * for everything the Host app reads: the defaults view's `view` and the
 * defaults callable responses.
 *
 * Published Host apps parse `preferences` with
 * ManagerEventSetupPreferences.fromSparseJson
 * (packages/catch_events/lib/domain/manager_event_setup_preferences.dart),
 * which refuses any key it does not know, so a projection carrying
 * collectionMethods breaks create, publish, offers and the defaults screens.
 * The Host build that reads collection methods reads the defaults view's
 * top-level collectionMethods field instead.
 *
 * Published Host apps still show and edit the organizer's payment page, so
 * while the payment link is on it is sent back as
 * `reusablePaymentPage {url, reusableForEvents: true}`. Those apps send only
 * the fields an organizer changed, so a save that leaves the page alone sends
 * nothing for it, and clearing it maps onto the link turning off (#3182).
 * Remove with the deprecated payload field once the Host build that writes
 * collectionMethods ships.
 *
 * Only the egress copy changes. The hashes are copied as they are: the
 * preferences hash never covered collectionMethods, and internal callers
 * (resolve, progressive setup, offers) keep reading the unstripped
 * projection.
 */
export function appManagerEventSetupDefaults(
  defaults: ManagerEventSetupDefaults
): AppManagerEventSetupDefaults {
  const {collectionMethods: _collectionMethods, ...preferences} =
    defaults.preferences;
  void _collectionMethods;
  const link = defaults.preferences.collectionMethods?.paymentLink;
  return {...defaults, preferences: link?.enabled === true && link.url ?
    {...preferences,
      reusablePaymentPage: {url: link.url, reusableForEvents: true}} :
    preferences};
}
