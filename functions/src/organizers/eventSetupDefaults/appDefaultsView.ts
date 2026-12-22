import type {
  EventSetupPreferences,
  ManagerEventSetupDefaults,
} from "./service";

/** The preferences the Host app reads: every key but collectionMethods. */
export type AppEventSetupPreferences =
  Omit<EventSetupPreferences, "collectionMethods">;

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
  return {...defaults, preferences};
}
