import Flutter
import Foundation
import XNotifyEventTracker

/// The Push plugin finds this class by its Objective-C name when both are installed.
@objc(XNotifyEventsPlugin)
public final class XNotifyEventsPlugin: NSObject, FlutterPlugin, EventsHostApi {
  private var tracker: EventTracker { EventTracker.shared }

  /// Whether the SDK records native screens itself. The first `initialize` decides,
  /// because the SDK ignores later ones.
  private static var nativeScreenViews: Bool?

  public static func register(with registrar: FlutterPluginRegistrar) {
    EventsHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: XNotifyEventsPlugin())
  }

  /// Lets iOS send waiting events in the background. Optional.
  ///
  /// Call it from the AppDelegate's `application(_:didFinishLaunchingWithOptions:)`.
  /// Flutter loads plugins after that, when registering a background task crashes the app.
  /// The README lists the Info.plist entries it needs.
  public static func registerBackgroundTasks() {
    EventTracker.shared.registerBackgroundTasks()
  }

  func initialize(eventKey: String, options: OptionsMessage) throws {
    try checkEnvironments()
    if Self.nativeScreenViews == nil {
      Self.nativeScreenViews = options.screenView
    }
    tracker.initialize(
      eventKey: eventKey,
      debug: options.debug,
      autoEvents: AutoEventConfig(
        appOpen: options.appOpen,
        screenView: options.screenView,
        appMinimized: options.appMinimized,
        userIdle: options.userIdle,
        appExit: options.appExit,
        sessionExpired: options.sessionExpired,
        sessionStart: options.sessionStart,
        firstOpen: options.firstOpen,
        deepLinkOpened: options.deepLinkOpened,
        userEngagement: options.userEngagement,
        formStart: options.formStart,
        formSubmit: options.formSubmit,
        viewSearchResults: options.searchResults,
        appUpdated: options.appUpdated,
        engagementHeartbeatSeconds: Int(options.engagementHeartbeatSeconds),
        idleTimeoutSeconds: Int(options.idleTimeoutSeconds),
        exitIntentTimeoutSeconds: Int(options.exitIntentTimeoutSeconds)
      ),
      // Dart runs after launch, when registering is a fatal error. See
      // `registerBackgroundTasks`.
      registerBackgroundTask: false
    )
  }

  /// An app must not mix, for example, staging Events with global Push.
  private func checkEnvironments() throws {
    let selector = NSSelectorFromString("xnotifyEnvironment")
    guard let push = NSClassFromString("XNotifyPushPlugin") as? NSObject.Type,
      push.responds(to: selector),
      let environment = push.perform(selector)?.takeUnretainedValue() as? String,
      environment != nativeEnvironment
    else { return }
    throw PigeonError(
      code: "environment_mismatch",
      message: "xnotify_events is for \(nativeEnvironment), but xnotify_push is for "
        + "\(environment). Install both from the same environment.",
      details: nil)
  }

  func track(name: String, properties: [String: Any?]) throws {
    tracker.track(name, properties: Self.withoutNSNull(properties))
  }

  func page(name: String, properties: [String: Any?]) throws {
    tracker.page(name, properties: Self.withoutNSNull(properties))
  }

  func setScreenName(name: String) throws {
    tracker.setScreenName(name)
    // With its own screen events off, the SDK only remembers the name.
    if Self.nativeScreenViews != true {
      tracker.track("screen_view", properties: ["screen_name": name])
    }
  }

  func trackSearch(term: String) throws {
    tracker.trackSearch(term)
  }

  func trackFormSubmit(fieldCount: Int64, secureFieldCount: Int64) throws {
    tracker.trackFormSubmit(fieldCount: Int(fieldCount), secureFieldCount: Int(secureFieldCount))
  }

  func identify(
    externalId: String?, phone: String?, email: String?, traits: [String: Any?]
  ) throws {
    tracker.identify(
      externalId: externalId, phone: phone, email: email, traits: Self.withoutNSNull(traits))
  }

  func reset() throws {
    tracker.reset()
  }

  func flush() throws {
    tracker.flush()
  }

  func handleDeepLink(url: String) throws {
    tracker.handleDeepLink(url)
  }

  func getCampaignId() throws -> String? {
    tracker.getCampaignId()
  }

  func clearCampaignId() throws {
    tracker.clearCampaignId()
  }

  func setTrackingEnabled(enabled: Bool) throws {
    tracker.setTrackingEnabled(enabled)
  }

  func deleteLocalData(completion: @escaping (Result<Bool, Error>) -> Void) {
    // The SDK may answer on its own thread, and Flutter accepts answers on the main one only.
    tracker.deleteLocalData(onResult: { deleted in
      DispatchQueue.main.async { completion(.success(deleted)) }
    })
  }

  // MARK: For the Push plugin, called by name

  @objc static func xnotifyEnvironment() -> String {
    nativeEnvironment
  }

  /// What Push reports, such as a tap, and the campaign it belongs to.
  @objc static func xnotifyTrack(_ name: String, properties: [String: Any]) {
    EventTracker.shared.track(name, properties: withoutNSNull(properties))
  }

  @objc static func xnotifySaveCampaignId(_ campaignId: String) {
    EventTracker.shared.saveCampaignId(campaignId)
  }

  @objc static func xnotifyClearCampaignId() {
    EventTracker.shared.clearCampaignId()
  }

  @objc static func xnotifyFlush() {
    EventTracker.shared.flush()
  }

  @objc static func xnotifyIdentify(_ user: [String: Any]) {
    EventTracker.shared.identify(
      externalId: user["externalId"] as? String,
      phone: user["phone"] as? String,
      email: user["email"] as? String,
      traits: user["traits"] as? [String: Any] ?? [:])
  }

  /// Flutter sends a Dart null inside a map as NSNull; the SDK expects nil.
  private static func withoutNSNull(_ map: [String: Any?]) -> [String: Any?] {
    map.mapValues { $0 is NSNull ? nil : $0 }
  }
}
