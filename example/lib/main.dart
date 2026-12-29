import 'dart:async';

import 'package:flutter/material.dart';
import 'package:xnotify_events/xnotify_events.dart';

// flutter run --dart-define=XNOTIFY_EVENT_KEY=your-key
const eventKey = String.fromEnvironment('XNOTIFY_EVENT_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (eventKey.isNotEmpty) {
    await XNotifyEvents.initialize(
      eventKey: eventKey,
      options: const XNotifyEventsOptions(debug: true),
    );
    await XNotifyEvents.setScreenName('home');
  }
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const MaterialApp(title: 'XNotify Events', home: HomePage());
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _status = eventKey.isEmpty
      ? 'No event key. Run with --dart-define=XNOTIFY_EVENT_KEY=...'
      : 'Ready';

  Future<void> _run(String label, Future<Object?> Function() action) async {
    String status;
    try {
      final result = await action();
      status = result == null ? '$label: done' : '$label: $result';
    } catch (error) {
      status = '$label failed: $error';
    }
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final actions = <String, Future<Object?> Function()>{
      'Track event': () => XNotifyEvents.track(
        'flutter_test_event',
        properties: {'source': 'example', 'count': 1, 'at': DateTime.now()},
      ),
      'Page view': () => XNotifyEvents.page('offers'),
      'Screen name': () => XNotifyEvents.setScreenName('cart'),
      'Search': () => XNotifyEvents.trackSearch('shoes'),
      'Form submit': () =>
          XNotifyEvents.trackFormSubmit(fieldCount: 3, secureFieldCount: 1),
      'Identify': () =>
          XNotifyEvents.identify(externalId: 'flutter-example-user'),
      'Reset': XNotifyEvents.reset,
      'Send now': XNotifyEvents.flush,
      'Tracking off': () => XNotifyEvents.setTrackingEnabled(false),
      'Tracking on': () => XNotifyEvents.setTrackingEnabled(true),
      'Delete local data': XNotifyEvents.deleteLocalData,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('XNotify Events')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_status),
          const SizedBox(height: 16),
          for (final MapEntry(key: label, value: action) in actions.entries)
            FilledButton(
              onPressed: eventKey.isEmpty
                  ? null
                  : () => unawaited(_run(label, action)),
              child: Text(label),
            ),
        ],
      ),
    );
  }
}
