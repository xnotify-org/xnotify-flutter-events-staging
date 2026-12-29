import 'package:flutter_test/flutter_test.dart';
import 'package:xnotify_events/src/messages.g.dart';
import 'package:xnotify_events/src/xnotify_events.dart' as src;
import 'package:xnotify_events/xnotify_events.dart';

/// Answers the platform channels the way the native side does, so these tests
/// also cover the message encoding.
class FakeNative {
  FakeNative() {
    const prefix = 'dev.flutter.pigeon.xnotify_events.EventsHostApi.';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final method in [
      'initialize', 'track', 'page', 'setScreenName', 'trackSearch',
      'trackFormSubmit', 'identify', 'reset', 'flush', 'handleDeepLink',
      'getCampaignId', 'clearCampaignId', 'setTrackingEnabled',
      'deleteLocalData', //
    ]) {
      messenger.setMockMessageHandler('$prefix$method', (data) async {
        final args = EventsHostApi.pigeonChannelCodec.decodeMessage(data);
        calls.add((method, args as List<Object?>?));
        return EventsHostApi.pigeonChannelCodec.encodeMessage(
          failing == method ? ['code', 'broken', null] : [results[method]],
        );
      });
    }
  }

  final calls = <(String, List<Object?>?)>[];
  final results = <String, Object?>{'deleteLocalData': true};
  String? failing;

  List<String> get log => [
    for (final (method, args) in calls)
      method == 'initialize' ? method : '$method(${args?.join(', ') ?? ''})',
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeNative native;

  setUp(() {
    native = FakeNative();
    src.XNotifyEvents.resetForTest();
  });

  Future<void> start() async {
    await XNotifyEvents.initialize(eventKey: 'key');
    native.calls.clear();
  }

  test('initialize sends the key and the default options', () async {
    await XNotifyEvents.initialize(eventKey: 'key');
    final (method, args) = native.calls.single;
    expect(method, 'initialize');
    expect(args![0], 'key');
    final options = args[1]! as OptionsMessage;
    expect(options.debug, isFalse);
    expect(options.screenView, isFalse);
    expect(options.idleTimeoutSeconds, 30);
    expect(options.exitIntentTimeoutSeconds, 15);
    expect(options.engagementHeartbeatSeconds, 0);
    expect([
      options.appOpen, options.appMinimized, options.userIdle, options.appExit,
      options.sessionStart, options.sessionExpired, options.firstOpen,
      options.deepLinkOpened, options.userEngagement, options.formStart,
      options.formSubmit, options.searchResults, options.appUpdated, //
    ], everyElement(isTrue));
  });

  test('each option reaches its own native field', () async {
    // One option on at a time, so two swapped fields can't go unnoticed.
    final flags = <XNotifyAutoEvents, bool Function(OptionsMessage)>{
      _only(appOpen: true): (o) => o.appOpen,
      _only(screenView: true): (o) => o.screenView,
      _only(appMinimized: true): (o) => o.appMinimized,
      _only(userIdle: true): (o) => o.userIdle,
      _only(appExit: true): (o) => o.appExit,
      _only(sessionStart: true): (o) => o.sessionStart,
      _only(sessionExpired: true): (o) => o.sessionExpired,
      _only(firstOpen: true): (o) => o.firstOpen,
      _only(deepLinkOpened: true): (o) => o.deepLinkOpened,
      _only(userEngagement: true): (o) => o.userEngagement,
      _only(formStart: true): (o) => o.formStart,
      _only(formSubmit: true): (o) => o.formSubmit,
      _only(searchResults: true): (o) => o.searchResults,
      _only(appUpdated: true): (o) => o.appUpdated,
    };
    for (final MapEntry(key: auto, value: read) in flags.entries) {
      native.calls.clear();
      await XNotifyEvents.initialize(
        eventKey: 'key',
        options: XNotifyEventsOptions(
          debug: true,
          autoEvents: auto,
          idleTimeoutSeconds: 1,
          exitIntentTimeoutSeconds: 2,
          engagementHeartbeatSeconds: 3,
        ),
      );
      final options = native.calls.single.$2![1]! as OptionsMessage;
      expect(read(options), isTrue);
      expect(flags.values.where((other) => other(options)), hasLength(1));
      expect(options.debug, isTrue);
      expect(options.idleTimeoutSeconds, 1);
      expect(options.exitIntentTimeoutSeconds, 2);
      expect(options.engagementHeartbeatSeconds, 3);
    }
  });

  test('initialize rejects an empty key', () async {
    await expectLater(
      XNotifyEvents.initialize(eventKey: ' '),
      throwsArgumentError,
    );
    expect(native.calls, isEmpty);
  });

  test('calls before initialize wait, in order, without blocking', () async {
    await XNotifyEvents.track('early');
    await XNotifyEvents.identify(externalId: 'u1');
    await XNotifyEvents.setScreenName('home');
    final campaign = XNotifyEvents.getCampaignId();
    native.results['getCampaignId'] = 'c1';
    // The native SDKs hold early track and page calls themselves.
    expect(native.log, ['track(early, {})']);

    await XNotifyEvents.initialize(eventKey: 'key');
    expect(await campaign, 'c1');
    await XNotifyEvents.flush();
    expect(native.log, [
      'track(early, {})',
      'initialize',
      'identify(u1, null, null, {})',
      'setScreenName(home)',
      'getCampaignId()',
      'flush()',
    ]);
  });

  test('waiting calls survive a failed initialize', () async {
    await XNotifyEvents.trackSearch('shoes');
    native.failing = 'initialize';
    await expectLater(
      XNotifyEvents.initialize(eventKey: 'key'),
      throwsA(anything),
    );
    native.failing = null;
    await XNotifyEvents.initialize(eventKey: 'key');
    expect(native.log.last, 'trackSearch(shoes)');
  });

  test('a refusal before initialize is sent before and after it', () async {
    await XNotifyEvents.setTrackingEnabled(false);
    await XNotifyEvents.initialize(eventKey: 'key');
    expect(native.log, [
      'setTrackingEnabled(false)',
      'initialize',
      'setTrackingEnabled(false)',
    ]);
  });

  test('track encodes nested values, dates and nulls', () async {
    await XNotifyEvents.track(
      'purchase',
      properties: {
        'price': 9.5,
        'coupon': null,
        'at': DateTime.utc(2026, 1, 2),
        'items': [
          {'sku': 'a', 'qty': 2},
        ],
      },
    );
    expect(native.calls.single.$2, [
      'purchase',
      {
        'price': 9.5,
        'coupon': null,
        'at': '2026-01-02T00:00:00.000Z',
        'items': [
          {'sku': 'a', 'qty': 2},
        ],
      },
    ]);
  });

  test('track rejects values the native SDK cannot send', () async {
    for (final bad in [
      Object(),
      double.nan,
      {1: 'a'},
      [Object()],
    ]) {
      await expectLater(
        XNotifyEvents.track('e', properties: {'p': bad}),
        throwsArgumentError,
      );
    }
    expect(native.calls, isEmpty);
  });

  test('identify needs an id, and setScreenName a name', () async {
    await start();
    await expectLater(XNotifyEvents.identify(), throwsArgumentError);
    await expectLater(XNotifyEvents.setScreenName(' '), throwsArgumentError);
    expect(native.calls, isEmpty);
  });

  test('every method reaches its native method', () async {
    await start();
    native.results['deleteLocalData'] = false;
    await XNotifyEvents.track('buy', properties: {'n': 1});
    await XNotifyEvents.page('offers', properties: {'n': 2});
    await XNotifyEvents.setScreenName('cart');
    await XNotifyEvents.trackSearch('shoes');
    await XNotifyEvents.trackFormSubmit(fieldCount: 3, secureFieldCount: 1);
    await XNotifyEvents.identify(phone: '92300', traits: {'plan': 'gold'});
    await XNotifyEvents.reset();
    await XNotifyEvents.flush();
    await XNotifyEvents.handleDeepLink(Uri.parse('https://a.b/c?campaign=1'));
    expect(await XNotifyEvents.getCampaignId(), isNull);
    await XNotifyEvents.clearCampaignId();
    await XNotifyEvents.setTrackingEnabled(false);
    expect(await XNotifyEvents.deleteLocalData(), isFalse);
    expect(native.log, [
      'track(buy, {n: 1})',
      'page(offers, {n: 2})',
      'setScreenName(cart)',
      'trackSearch(shoes)',
      'trackFormSubmit(3, 1)',
      'identify(null, 92300, null, {plan: gold})',
      'reset()',
      'flush()',
      'handleDeepLink(https://a.b/c?campaign=1)',
      'getCampaignId()',
      'clearCampaignId()',
      'setTrackingEnabled(false)',
      'deleteLocalData()',
    ]);
  });
}

XNotifyAutoEvents _only({
  bool appOpen = false,
  bool screenView = false,
  bool appMinimized = false,
  bool userIdle = false,
  bool appExit = false,
  bool sessionStart = false,
  bool sessionExpired = false,
  bool firstOpen = false,
  bool deepLinkOpened = false,
  bool userEngagement = false,
  bool formStart = false,
  bool formSubmit = false,
  bool searchResults = false,
  bool appUpdated = false,
}) => XNotifyAutoEvents(
  appOpen: appOpen,
  screenView: screenView,
  appMinimized: appMinimized,
  userIdle: userIdle,
  appExit: appExit,
  sessionStart: sessionStart,
  sessionExpired: sessionExpired,
  firstOpen: firstOpen,
  deepLinkOpened: deepLinkOpened,
  userEngagement: userEngagement,
  formStart: formStart,
  formSubmit: formSubmit,
  searchResults: searchResults,
  appUpdated: appUpdated,
);
