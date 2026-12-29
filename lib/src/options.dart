/// Options for `XNotifyEvents.initialize`.
class XNotifyEventsOptions {
  const XNotifyEventsOptions({
    this.debug = false,
    this.autoEvents = const XNotifyAutoEvents(),
    this.idleTimeoutSeconds = 30,
    this.exitIntentTimeoutSeconds = 15,
    this.engagementHeartbeatSeconds = 0,
  });

  /// Prints SDK logs.
  final bool debug;

  /// Which events the SDK sends by itself.
  final XNotifyAutoEvents autoEvents;

  /// How long without activity counts as idle.
  final int idleTimeoutSeconds;

  /// How long in the background counts as leaving the app.
  final int exitIntentTimeoutSeconds;

  /// How often to report engagement. 0 leaves it off.
  final int engagementHeartbeatSeconds;
}

/// The events the SDK can send by itself. All are on, except [screenView].
class XNotifyAutoEvents {
  const XNotifyAutoEvents({
    this.appOpen = true,
    this.screenView = false,
    this.appMinimized = true,
    this.userIdle = true,
    this.appExit = true,
    this.sessionStart = true,
    this.sessionExpired = true,
    this.firstOpen = true,
    this.deepLinkOpened = true,
    this.userEngagement = true,
    this.formStart = true,
    this.formSubmit = true,
    this.searchResults = true,
    this.appUpdated = true,
  });

  /// Turns every automatic event off.
  static const none = XNotifyAutoEvents(
    appOpen: false,
    appMinimized: false,
    userIdle: false,
    appExit: false,
    sessionStart: false,
    sessionExpired: false,
    firstOpen: false,
    deepLinkOpened: false,
    userEngagement: false,
    formStart: false,
    formSubmit: false,
    searchResults: false,
    appUpdated: false,
  );

  final bool appOpen;

  /// Reports native screens. A Flutter app usually has only one, so leave this off
  /// and call `XNotifyEvents.setScreenName` on each Flutter screen instead.
  final bool screenView;
  final bool appMinimized;
  final bool userIdle;
  final bool appExit;
  final bool sessionStart;
  final bool sessionExpired;
  final bool firstOpen;
  final bool deepLinkOpened;
  final bool userEngagement;

  /// Watches native text fields. Flutter draws its own, so don't expect this event.
  final bool formStart;

  /// Off also stops `XNotifyEvents.trackFormSubmit`.
  final bool formSubmit;

  /// Off also stops `XNotifyEvents.trackSearch`.
  final bool searchResults;
  final bool appUpdated;
}
