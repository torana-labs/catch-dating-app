import Flutter
import ContactsUI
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
    if let contactsRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "NativePhoneContactsPlugin") {
      NativePhoneContactsPlugin.register(with: contactsRegistrar)
    }
    if let storageRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "OnDeviceStoragePlugin") {
      OnDeviceStoragePlugin.register(with: storageRegistrar)
    }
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

// Selected records only: CNContactPicker needs no CNContactStore authorization.
private final class NativePhoneContactsPlugin: NSObject, FlutterPlugin,
  CNContactPickerDelegate, UIAdaptivePresentationControllerDelegate {
  private var pending: FlutterResult?
  private weak var picker: CNContactPickerViewController?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "catch/phone_contacts", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(NativePhoneContactsPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "pickContacts" else { result(FlutterMethodNotImplemented); return }
    guard pending == nil else { result(["status": "failed"]); return }
    let root = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
      .first { $0.isKeyWindow }?.rootViewController
    var top = root
    while let presented = top?.presentedViewController { top = presented }
    guard let presenter = top, presenter.viewIfLoaded?.window != nil,
      !presenter.isBeingDismissed else { result(["status": "unavailable"]); return }
    let controller = CNContactPickerViewController()
    controller.delegate = self
    controller.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    pending = result
    picker = controller
    presenter.present(controller, animated: true)
    controller.presentationController?.delegate = self
  }

  // Implementing the plural delegate opts into system multi-selection.
  func contactPicker(_ picker: CNContactPickerViewController, didSelect contacts: [CNContact]) {
    guard contacts.count <= 100 else { finish(["status": "too_many"]); return }
    let selected: [[String: Any]] = contacts.map { contact in
      ["id": contact.identifier,
       "name": CNContactFormatter.string(from: contact, style: .fullName) ?? "",
       "phones": contact.phoneNumbers.map { number in
         ["value": number.value.stringValue,
          "label": number.label.map { CNLabeledValue<CNPhoneNumber>.localizedString(forLabel: $0) } ?? ""]
       }]
    }
    finish(["status": "selected", "contacts": selected])
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    finish(["status": "cancelled"])
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(["status": "cancelled"])
  }

  private func finish(_ response: [String: Any]) {
    let callback = pending
    pending = nil
    picker?.dismiss(animated: true)
    picker = nil
    callback?(response)
  }
}

/// Leaves the folder for what stays on this phone out of iCloud and computer
/// backups. Dart opens nothing in it until this answers.
private final class OnDeviceStoragePlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "catch/on_device_storage", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(OnDeviceStoragePlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "leaveOutOfBackups" else { result(FlutterMethodNotImplemented); return }
    guard let path = call.arguments as? String else {
      result(FlutterError(code: "invalid", message: "A folder is required.", details: nil))
      return
    }
    var folder = URL(fileURLWithPath: path, isDirectory: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    do {
      try folder.setResourceValues(values)
      result(nil)
    } catch {
      result(FlutterError(code: "failed", message: "The folder could not be left out of backups.", details: nil))
    }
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
  /// one, so any request it serves proves the
  /// App Check instance in use came from that factory, not from the SDK's or
  /// the FlutterFire plugin's default (the 18 Dec 2026 outage).
  /// integration_test/app_check_provider_probe.dart checks it. Simulator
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
