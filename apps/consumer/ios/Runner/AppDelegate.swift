import Flutter
import EventKit
import EventKitUI
import FirebaseAppCheck
import FirebaseAuth
import FirebaseCore
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Before anything else: Firebase creates its App Check instance during
    // native startup, before the Dart side's FirebaseAppCheck.activate() runs,
    // and keeps the provider it was created with. Without a factory here that
    // provider is DeviceCheck, which this project does not use, so every
    // request is refused. See OutmoreAppCheckProviderFactory.
    AppCheck.setAppCheckProviderFactory(OutmoreAppCheckProviderFactory())
    application.registerForRemoteNotifications()
    if let rawMapsApiKey = Bundle.main.object(forInfoDictionaryKey: "GoogleMapsApiKey") as? String {
      let mapsApiKey = rawMapsApiKey
        .replacingOccurrences(of: "keyString:", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      if !mapsApiKey.isEmpty, !mapsApiKey.hasPrefix("$(") {
        GMSServices.provideAPIKey(mapsApiKey)
      } else {
        NSLog(
          "[Catch] GoogleMapsApiKey is empty or unsubstituted; "
            + "GMSServices.provideAPIKey was skipped. Map screens will crash. "
            + "Check ios/Flutter/GoogleMapsKeys.xcconfig and the build pipeline."
        )
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if Auth.auth().canHandle(url) {
      return true
    }

    return super.application(app, open: url, options: options)
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    Auth.auth().setAPNSToken(deviceToken, type: .unknown)
    super.application(
      application,
      didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
    )
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    super.application(
      application,
      didFailToRegisterForRemoteNotificationsWithError: error
    )
  }

  override func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) {
    if Auth.auth().canHandleNotification(userInfo) {
      completionHandler(.noData)
      return
    }

    super.application(
      application,
      didReceiveRemoteNotification: userInfo,
      fetchCompletionHandler: completionHandler
    )
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    #if targetEnvironment(simulator)
      if let probeRegistrar = engineBridge.pluginRegistry.registrar(
        forPlugin: "OutmoreAppCheckProbePlugin"
      ) {
        OutmoreAppCheckProbePlugin.register(with: probeRegistrar)
      }
    #endif
    guard let registrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "NativeCalendarPlugin"
    ) else {
      NSLog("[Catch] NativeCalendarPlugin registrar unavailable")
      return
    }
    NativeCalendarPlugin.register(with: registrar)
  }
}

private final class NativeCalendarPlugin: NSObject, FlutterPlugin {
  private static let channelName = "catch/calendar"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = NativeCalendarPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "addToCalendar" else {
      result(FlutterMethodNotImplemented)
      return
    }

    guard let arguments = call.arguments as? [String: Any] else {
      result(false)
      return
    }

    addToCalendar(arguments: arguments, result: result)
  }

  private func addToCalendar(arguments: [String: Any], result: @escaping FlutterResult) {
    guard
      let title = arguments["title"] as? String,
      let startMillis = arguments["startTimeMillis"] as? NSNumber,
      let endMillis = arguments["endTimeMillis"] as? NSNumber
    else {
      result(false)
      return
    }

    let eventStore = EKEventStore()
    let event = EKEvent(eventStore: eventStore)
    event.title = title
    event.notes = arguments["description"] as? String
    event.location = arguments["location"] as? String
    event.startDate = Date(timeIntervalSince1970: startMillis.doubleValue / 1000)
    event.endDate = Date(timeIntervalSince1970: endMillis.doubleValue / 1000)

    presentEventEditorWhenAuthorized(
      event: event,
      eventStore: eventStore,
      result: result
    )
  }

  private func presentEventEditorWhenAuthorized(
    event: EKEvent,
    eventStore: EKEventStore,
    result: @escaping FlutterResult
  ) {
    let status = EKEventStore.authorizationStatus(for: .event)

    if #available(iOS 17.0, *) {
      switch status {
      case .fullAccess, .writeOnly, .authorized:
        presentEventEditor(event: event, eventStore: eventStore, result: result)
      case .notDetermined:
        eventStore.requestWriteOnlyAccessToEvents { granted, _ in
          DispatchQueue.main.async {
            guard granted else {
              result(false)
              return
            }
            self.presentEventEditor(
              event: event,
              eventStore: eventStore,
              result: result
            )
          }
        }
      case .denied, .restricted:
        result(false)
      @unknown default:
        result(false)
      }
    } else {
      if status == .authorized {
        presentEventEditor(event: event, eventStore: eventStore, result: result)
      } else if status == .notDetermined {
        eventStore.requestAccess(to: .event) { granted, _ in
          DispatchQueue.main.async {
            guard granted else {
              result(false)
              return
            }
            self.presentEventEditor(
              event: event,
              eventStore: eventStore,
              result: result
            )
          }
        }
      } else {
        result(false)
      }
    }
  }

  private func presentEventEditor(
    event: EKEvent,
    eventStore: EKEventStore,
    result: @escaping FlutterResult
  ) {
    guard Thread.isMainThread else {
      DispatchQueue.main.async {
        self.presentEventEditor(
          event: event,
          eventStore: eventStore,
          result: result
        )
      }
      return
    }

    guard let presentingController = topViewController() else {
      result(false)
      return
    }

    let editor = EKEventEditViewController()
    editor.event = event
    editor.eventStore = eventStore
    editor.editViewDelegate = self
    editor.modalPresentationStyle = .fullScreen

    presentingController.present(editor, animated: true) {
      result(true)
    }
  }

  private func topViewController() -> UIViewController? {
    let root = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }?
      .rootViewController

    var top = root
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}

extension NativeCalendarPlugin: EKEventEditViewDelegate {
  func eventEditViewController(
    _ controller: EKEventEditViewController,
    didCompleteWith action: EKEventEditViewAction
  ) {
    controller.dismiss(animated: true)
  }
}

/// Chooses the App Check provider natively, so it is in place before Firebase
/// creates its App Check instance during native startup.
///
/// On a device that is App Attest, the provider registered for both iOS apps
/// in Firebase. A simulator cannot attest, so it uses the debug provider
/// (through OutmoreSimulatorAppCheckProvider, which the provider check reads): its
/// token must be registered in Firebase (App Check, Manage debug tokens), and
/// FIRAAppCheckDebugToken in the scheme pins it. The Dart side still calls
/// FirebaseAppCheck.activate() with App Attest, which agrees with this.
final class OutmoreAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
  func createProvider(with app: FirebaseApp) -> (any AppCheckProvider)? {
    #if targetEnvironment(simulator)
      return OutmoreSimulatorAppCheckProvider(app: app)
    #else
      return AppAttestProvider(app: app)
    #endif
  }
}

#if targetEnvironment(simulator)
  /// The simulator's App Check provider: Firebase's debug provider, counting
  /// the token requests it serves. Only OutmoreAppCheckProviderFactory makes
  /// one, so a count that rises when Dart forces a token refresh proves the
  /// App Check instance in use came from that factory, not from the SDK's or
  /// the FlutterFire plugin's default (the 18 Dec 2026 outage).
  /// integration_test/app_check_provider_test.dart asserts it. Simulator
  /// builds only: device and App Store builds use AppAttestProvider directly.
  final class OutmoreSimulatorAppCheckProvider: NSObject, AppCheckProvider {
    private static let lock = NSLock()
    private static var servedRequests = 0

    static var tokenRequestsServed: Int {
      lock.lock()
      defer { lock.unlock() }
      return servedRequests
    }

    private let debugProvider: AppCheckDebugProvider

    init?(app: FirebaseApp) {
      guard let debugProvider = AppCheckDebugProvider(app: app) else { return nil }
      self.debugProvider = debugProvider
    }

    func getToken(completion handler: @escaping (AppCheckToken?, (any Error)?) -> Void) {
      Self.recordRequest()
      debugProvider.getToken(completion: handler)
    }

    func getLimitedUseToken(
      completion handler: @escaping (AppCheckToken?, (any Error)?) -> Void
    ) {
      Self.recordRequest()
      debugProvider.getLimitedUseToken(completion: handler)
    }

    private static func recordRequest() {
      lock.lock()
      servedRequests += 1
      lock.unlock()
    }
  }

  /// Tells the App Check provider check how many token requests
  /// OutmoreSimulatorAppCheckProvider has served. It reports a count, never a
  /// token. Simulator builds only.
  private final class OutmoreAppCheckProbePlugin: NSObject, FlutterPlugin {
    static func register(with registrar: FlutterPluginRegistrar) {
      let channel = FlutterMethodChannel(
        name: "outmore/app_check_probe",
        binaryMessenger: registrar.messenger()
      )
      registrar.addMethodCallDelegate(OutmoreAppCheckProbePlugin(), channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
      guard call.method == "tokenRequestsServed" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(OutmoreSimulatorAppCheckProvider.tokenRequestsServed)
    }
  }
#endif
