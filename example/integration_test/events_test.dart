import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:xnotify_events/xnotify_events.dart';

/// Runs the plugin with the native SDK on a phone or emulator. The key doesn't exist, so
/// nothing here depends on the server.
///
///     flutter test integration_test
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the native SDK starts from Dart and answers', (tester) async {
    await XNotifyEvents.setScreenName('early');
    final early = XNotifyEvents.getCampaignId();
    await XNotifyEvents.initialize(
      eventKey: 'flutter-integration-test',
      options: const XNotifyEventsOptions(debug: true),
    );
    expect(await early, isNull);

    await XNotifyEvents.track(
      'event',
      properties: {
        'none': null,
        'at': DateTime.now(),
        'list': [
          1,
          {'a': 2.5},
        ],
      },
    );
    await XNotifyEvents.page('offers');
    await XNotifyEvents.setScreenName('home');
    await XNotifyEvents.trackSearch('shoes');
    await XNotifyEvents.trackFormSubmit(fieldCount: 3, secureFieldCount: 1);
    await XNotifyEvents.identify(externalId: 'user-1', traits: {'plan': 'a'});
    await XNotifyEvents.handleDeepLink(Uri.parse('https://example.com/?a=1'));
    await XNotifyEvents.clearCampaignId();
    await XNotifyEvents.flush();
    await XNotifyEvents.reset();
    await XNotifyEvents.setTrackingEnabled(false);
    await XNotifyEvents.setTrackingEnabled(true);
    expect(await XNotifyEvents.deleteLocalData(), isTrue);
  });
}
