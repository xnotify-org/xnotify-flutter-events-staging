import 'package:pigeon/pigeon.dart';

// The contract between Dart and the native SDKs. After editing, run:
//   dart run pigeon --input pigeon/messages.dart
// Nothing here may be specific to one platform: iOS and Android implement the same
// interface.

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'xnotify_events',
    dartOut: 'lib/src/messages.g.dart',
    swiftOut: 'ios/xnotify_events/Sources/xnotify_events/Messages.g.swift',
    kotlinOut:
        'android/src/main/kotlin/ai/xnotify/flutter/events/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'ai.xnotify.flutter.events'),
  ),
)
class OptionsMessage {
  OptionsMessage({
    required this.debug,
    required this.appOpen,
    required this.screenView,
    required this.appMinimized,
    required this.userIdle,
    required this.appExit,
    required this.sessionStart,
    required this.sessionExpired,
    required this.firstOpen,
    required this.deepLinkOpened,
    required this.userEngagement,
    required this.formStart,
    required this.formSubmit,
    required this.searchResults,
    required this.appUpdated,
    required this.idleTimeoutSeconds,
    required this.exitIntentTimeoutSeconds,
    required this.engagementHeartbeatSeconds,
  });

  final bool debug;
  final bool appOpen;
  final bool screenView;
  final bool appMinimized;
  final bool userIdle;
  final bool appExit;
  final bool sessionStart;
  final bool sessionExpired;
  final bool firstOpen;
  final bool deepLinkOpened;
  final bool userEngagement;
  final bool formStart;
  final bool formSubmit;
  final bool searchResults;
  final bool appUpdated;
  final int idleTimeoutSeconds;
  final int exitIntentTimeoutSeconds;
  final int engagementHeartbeatSeconds;
}

@HostApi()
abstract class EventsHostApi {
  void initialize(String eventKey, OptionsMessage options);
  void track(String name, Map<String, Object?> properties);
  void page(String name, Map<String, Object?> properties);
  void setScreenName(String name);
  void trackSearch(String term);
  void trackFormSubmit(int fieldCount, int secureFieldCount);
  void identify(
    String? externalId,
    String? phone,
    String? email,
    Map<String, Object?> traits,
  );
  void reset();
  void flush();
  void handleDeepLink(String url);
  String? getCampaignId();
  void clearCampaignId();
  void setTrackingEnabled(bool enabled);
  @async
  bool deleteLocalData();
}
