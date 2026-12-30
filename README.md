# xnotify_events

Event tracking for Flutter apps on iOS and Android.

## Requirements

- Flutter 3.41 or later.
- iOS 13 or later and Xcode 26.1.1 or later. With Xcode 27.3, the app itself needs iOS 15 or later. CocoaPods isn't supported.
- Android 6 (API 23) or later, or your Flutter version's own minimum if that is higher.

## Install

Add this to the app's `pubspec.yaml`, with the newest version from `CHANGELOG.md` as `ref`, and run `flutter pub get`:

```yaml
dependencies:
  xnotify_events:
    git:
      url: https://github.com/xnotify-org/xnotify-flutter-events-staging
      ref: 1.0.1

flutter:
  config:
    enable-swift-package-manager: true
```

The last three lines are for iOS. Flutter 3.41 has Swift packages off, and without them the iOS build stops with "Module 'xnotify_events' not found" or a message that names the plugin.

The plugin isn't on pub.dev, so always install it from this address. In an app with both XNotify plugins, take both from the same environment. Otherwise `initialize` fails with an error that names the two.

To run the plugin's `example` app, clone the repository into a folder with the plugin's name. With any other name, the iOS build stops with "unable to override package".

```sh
git clone https://github.com/xnotify-org/xnotify-flutter-events-staging xnotify_events
```

Android finds the native SDK by itself. Only if `android/settings.gradle.kts` uses `PREFER_SETTINGS`, add `maven("https://maven.xnotify.ai")` to the repositories there.

## Start

```dart
import 'package:xnotify_events/xnotify_events.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await XNotifyEvents.initialize(eventKey: 'YOUR_EVENT_KEY');
  runApp(const MyApp());
}
```

The event key is in the XNotify portal. Nothing else is needed on either platform.

## Record events

```dart
XNotifyEvents.track('add_to_cart', properties: {'sku': 'A1', 'price': 9.5});
XNotifyEvents.page('Product', properties: {'id': 12});
XNotifyEvents.trackSearch('blue shoes');
XNotifyEvents.trackFormSubmit(fieldCount: 4, secureFieldCount: 1);
```

The SDK records opening the app, sessions and similar events by itself. Choose which with `XNotifyEventsOptions(autoEvents: ...)`.

Flutter shows its screens inside one native screen, so name each one when it opens or is returned to:

```dart
XNotifyEvents.setScreenName('Home'); // also records a screen_view
```

## Users

```dart
await XNotifyEvents.identify(externalId: 'user-42', phone: '+923001234567');
await XNotifyEvents.reset(); // on logout
```

In an app that also has `xnotify_push`, use that plugin's `identify` and `logout` instead. It passes the user on to Events.

## Privacy

```dart
await XNotifyEvents.setTrackingEnabled(false); // before initialize if the user has already refused
await XNotifyEvents.deleteLocalData();
```

## Sending in the background on iOS

Optional. iOS can then send waiting events while the app is in the background. With `xnotify_push`, run `dart run xnotify_push:setup_ios --events-background`. Without it:

1. In `ios/Runner/AppDelegate.swift`, add `import xnotify_events`, and at the start of `application(_:didFinishLaunchingWithOptions:)`:

   ```swift
   XNotifyEventsPlugin.registerBackgroundTasks()
   ```
2. In `ios/Runner/Info.plist`:

   ```xml
   <key>BGTaskSchedulerPermittedIdentifiers</key>
   <array><string>com.xnotify.eventtracker.flush</string></array>
   <key>UIBackgroundModes</key>
   <array><string>fetch</string></array>
   ```

## Known limits

- `form_start` watches native text fields. Flutter draws its own, so don't expect it.

## Native SDKs in this version

iOS 1.2.11 and Android 1.2.11.
