// The Recents screen's close controls (the x on a card, the swipe up, and
// "Clear all") must close the app on the phone, not only remove the card. This
// file has its own copy of the store singleton, with a phone that has apps, so
// the store is not in its web preview.
import 'dart:typed_data';

import 'package:dev_launcher/dartvel_client/dartvel_client.dart';
import 'package:dev_launcher/services/launcher_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const List<String> _bindings = <String>['apps.list', 'apps.icon', 'apps.open', 'apps.isDefaultLauncher', 'apps.defaultFor', 'apps.closeApp'];

final List<String> _closed = <String>[];
bool _phoneRefuses = false;

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 10; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openRecents(WidgetTester tester) async {
  tester.view.physicalSize = const Size(720, 1520);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(createDartvelApp());
    for (int frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await LauncherStore.instance.clearRecents();
    await LauncherStore.instance.open('com.termux');
    await LauncherStore.instance.open('com.slack');
  });
  await _settle(tester);
  await tester.tap(find.bySemanticsLabel('Recent apps').first, warnIfMissed: false);
  await _settle(tester);
}

void main() {
  setUp(() {
    _closed.clear();
    _phoneRefuses = false;
    DVDeviceStorage.useAdapters(DVMemoryFileStorageAdapter());
    DVNativeBridge.register('apps.list', (Object? _) => <Object?>[
          <String, Object?>{'package': 'com.termux', 'label': 'Termux'},
          <String, Object?>{'package': 'com.slack', 'label': 'Slack'},
        ]);
    DVNativeBridge.register('apps.icon', (Object? _) => Uint8List.fromList(<int>[1, 2, 3]));
    DVNativeBridge.register('apps.open', (Object? _) => true);
    DVNativeBridge.register('apps.isDefaultLauncher', (Object? _) => true);
    DVNativeBridge.register('apps.defaultFor', (Object? _) => null);
    DVNativeBridge.register('apps.closeApp', (Object? arguments) {
      if (_phoneRefuses) throw StateError('SecurityException');
      _closed.add('${(arguments as Map)['package']}');
      return true;
    });
  });

  tearDown(() {
    for (final String binding in _bindings) {
      DVNativeBridge.unregister(binding);
    }
    DVDeviceStorage.reset();
  });

  testWidgets('the x on a card closes the app on the phone and removes the card', (WidgetTester tester) async {
    await _openRecents(tester);
    expect(find.bySemanticsLabel('Open Termux'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Close Termux'), warnIfMissed: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _settle(tester);
    expect(_closed, <String>['com.termux']);
    expect(find.bySemanticsLabel('Open Termux'), findsNothing);
    expect(find.bySemanticsLabel('Open Slack'), findsOneWidget);
  });

  testWidgets('swiping a card up closes the app on the phone', (WidgetTester tester) async {
    await _openRecents(tester);
    await tester.fling(find.bySemanticsLabel('Open Slack'), const Offset(0, -300), 1500, warnIfMissed: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _settle(tester);
    expect(_closed, <String>['com.slack']);
    expect(find.bySemanticsLabel('Open Slack'), findsNothing);
  });

  testWidgets('a phone that refuses keeps the card and says so', (WidgetTester tester) async {
    _phoneRefuses = true;
    await _openRecents(tester);
    await tester.tap(find.bySemanticsLabel('Close Termux'), warnIfMissed: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _settle(tester);
    expect(find.bySemanticsLabel('Open Termux'), findsOneWidget, reason: 'the app may still be running');
    expect(find.textContaining('Could not close Termux'), findsOneWidget);
  });

  testWidgets('"Clear all" closes every app on the phone', (WidgetTester tester) async {
    await _openRecents(tester);
    final Finder clearAll = find.bySemanticsLabel(RegExp('^Clear all'));
    await tester.dragUntilVisible(clearAll, find.bySemanticsLabel('Open Termux'), const Offset(-200, 0));
    await tester.tap(clearAll);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _settle(tester);
    expect(_closed, unorderedEquals(<String>['com.termux', 'com.slack']));
    expect(LauncherStore.instance.current.recents, isEmpty);
  });
}
