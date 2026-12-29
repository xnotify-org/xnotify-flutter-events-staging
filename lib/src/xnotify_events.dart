import 'dart:async';

import 'package:flutter/foundation.dart';

import 'messages.g.dart';
import 'options.dart';

/// The XNotify Events SDK.
///
/// Call [initialize] once, before `runApp`.
abstract final class XNotifyEvents {
  static final _api = EventsHostApi();
  static final _waiting = <Future<void> Function()>[];
  static bool _started = false;

  /// Starts tracking, with the event key from the XNotify portal.
  static Future<void> initialize({
    required String eventKey,
    XNotifyEventsOptions options = const XNotifyEventsOptions(),
  }) async {
    if (eventKey.trim().isEmpty) {
      throw ArgumentError.value(eventKey, 'eventKey', 'must not be empty');
    }
    final auto = options.autoEvents;
    await _api.initialize(
      eventKey,
      OptionsMessage(
        debug: options.debug,
        appOpen: auto.appOpen,
        screenView: auto.screenView,
        appMinimized: auto.appMinimized,
        userIdle: auto.userIdle,
        appExit: auto.appExit,
        sessionStart: auto.sessionStart,
        sessionExpired: auto.sessionExpired,
        firstOpen: auto.firstOpen,
        deepLinkOpened: auto.deepLinkOpened,
        userEngagement: auto.userEngagement,
        formStart: auto.formStart,
        formSubmit: auto.formSubmit,
        searchResults: auto.searchResults,
        appUpdated: auto.appUpdated,
        idleTimeoutSeconds: options.idleTimeoutSeconds,
        exitIntentTimeoutSeconds: options.exitIntentTimeoutSeconds,
        engagementHeartbeatSeconds: options.engagementHeartbeatSeconds,
      ),
    );
    while (_waiting.isNotEmpty) {
      await _waiting.removeAt(0)();
    }
    _started = true;
  }

  /// Records an event.
  ///
  /// Property values can be null, bool, num, String, DateTime (sent as UTC
  /// ISO 8601 text), or lists and string-keyed maps of those. Anything else
  /// throws an [ArgumentError].
  ///
  /// Before [initialize], the SDK holds up to 100 [track] and [page] calls for 10
  /// seconds each.
  static Future<void> track(
    String name, {
    Map<String, Object?> properties = const {},
  }) async => _api.track(name, _encodeMap(properties));

  /// Records a page view.
  static Future<void> page(
    String name, {
    Map<String, Object?> properties = const {},
  }) async => _api.page(name, _encodeMap(properties));

  /// Names the current Flutter screen and records a `screen_view` for it. Call it
  /// each time a screen opens or is returned to.
  static Future<void> setScreenName(String name) async {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    await _send(() => _api.setScreenName(name));
  }

  /// Records a search.
  static Future<void> trackSearch(String term) =>
      _send(() => _api.trackSearch(term));

  /// Records a submitted form. [secureFieldCount] is how many of the fields hold
  /// secrets, such as passwords.
  static Future<void> trackFormSubmit({
    required int fieldCount,
    int secureFieldCount = 0,
  }) => _send(() => _api.trackFormSubmit(fieldCount, secureFieldCount));

  /// Links events to a user. Pass at least one of the three ids.
  ///
  /// In an app that also has `xnotify_push`, log in with that plugin instead. It
  /// passes the user on to Events.
  static Future<void> identify({
    String? externalId,
    String? phone,
    String? email,
    Map<String, Object?> traits = const {},
  }) async {
    if (externalId == null && phone == null && email == null) {
      throw ArgumentError('identify needs an externalId, phone or email');
    }
    final encoded = _encodeMap(traits);
    await _send(() => _api.identify(externalId, phone, email, encoded));
  }

  /// Clears the user on logout. It doesn't stop pushes: in an app that also has
  /// `xnotify_push`, log out with that plugin instead.
  static Future<void> reset() => _send(_api.reset);

  /// Sends waiting events now.
  static Future<void> flush() => _send(_api.flush);

  /// Reads the campaign details from a link that opened the app.
  static Future<void> handleDeepLink(Uri url) =>
      _send(() => _api.handleDeepLink('$url'));

  /// The saved push campaign, or null.
  static Future<String?> getCampaignId() => _ask(_api.getCampaignId);

  /// Clears the saved push campaign.
  static Future<void> clearCampaignId() => _send(_api.clearCampaignId);

  /// Records the user's tracking consent. Call it with false before [initialize]
  /// if the user has already refused.
  static Future<void> setTrackingEnabled(bool enabled) async {
    // Sent at once, so no launch event slips out, and again once the SDK has
    // started, in case it was too early for the native side to keep.
    await _api.setTrackingEnabled(enabled);
    if (!_started) await _send(() => _api.setTrackingEnabled(enabled));
  }

  /// Deletes the events and data stored on the device. Returns whether it worked.
  static Future<bool> deleteLocalData() => _ask(_api.deleteLocalData);

  /// Before [initialize], the native SDKs ignore most calls, so they wait here. The
  /// caller doesn't wait, because it may be about to call [initialize] itself.
  static Future<void> _send(Future<void> Function() call) {
    if (_started) return call();
    _waiting.add(() async {
      try {
        await call();
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'xnotify_events',
          ),
        );
      }
    });
    return Future.value();
  }

  /// Like [_send], but the caller needs the answer and so waits for [initialize].
  static Future<T> _ask<T>(Future<T> Function() call) {
    if (_started) return call();
    final answer = Completer<T>();
    _waiting.add(() async {
      try {
        answer.complete(await call());
      } catch (error, stack) {
        answer.completeError(error, stack);
      }
    });
    return answer.future;
  }

  /// For tests: forgets that the SDK was started.
  @visibleForTesting
  static void resetForTest() {
    _started = false;
    _waiting.clear();
  }
}

Map<String, Object?> _encodeMap(Map<String, Object?> map) => {
  for (final MapEntry(:key, :value) in map.entries) key: _encode(value, key),
};

Object? _encode(Object? value, String path) => switch (value) {
  double() when !value.isFinite => throw ArgumentError.value(
    value,
    path,
    'must be a finite number',
  ),
  null || bool() || num() || String() => value,
  DateTime() => value.toUtc().toIso8601String(),
  List() => [for (final (i, item) in value.indexed) _encode(item, '$path[$i]')],
  Map() => _encodeMap(
    value.map((key, item) => MapEntry(_key(key, path), item)),
  ),
  _ => throw ArgumentError.value(value, path, 'unsupported property type'),
};

String _key(Object? key, String path) => key is String
    ? key
    : throw ArgumentError.value(key, path, 'map keys must be strings');
