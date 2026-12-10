// Closing an app in Dev Launcher's own Recents. A phone's Recents closes the
// app as well as dropping its card; here the card went and the app kept
// running. The store now asks the phone to stop the app first
// (DV.Platform.apps.closeApp), then forgets the card, and keeps the card when
// the phone raised an error.
import 'dart:typed_data';

import 'package:dev_launcher/dartvel_client/dartvel_client.dart';
import 'package:dev_launcher/services/launcher_store.dart';
import 'package:flutter_test/flutter_test.dart';

const List<String> _bindings = <String>['apps.list', 'apps.icon', 'apps.open', 'apps.isDefaultLauncher', 'apps.defaultFor', 'apps.closeApp'];

/// The phone with [closeApp] answering the close request: it records the
/// packages it was asked to stop, and answers with [closeAnswer].
class ClosingPhone {
  final List<String> closed = <String>[];
  Object? Function(String package) closeAnswer = (String _) => true;

  void install({bool withClose = true}) {
    const Map<String, String> installed = <String, String>{'com.termux': 'Termux', 'com.slack': 'Slack', 'com.whatsapp': 'WhatsApp'};
    DVNativeBridge.register('apps.list', (Object? _) => <Object?>[for (final MapEntry<String, String> app in installed.entries) <String, Object?>{'package': app.key, 'label': app.value}]);
    DVNativeBridge.register('apps.icon', (Object? _) => Uint8List.fromList(<int>[1, 2, 3]));
    DVNativeBridge.register('apps.open', (Object? _) => true);
    DVNativeBridge.register('apps.isDefaultLauncher', (Object? _) => true);
    DVNativeBridge.register('apps.defaultFor', (Object? _) => null);
    if (withClose) {
      DVNativeBridge.register('apps.closeApp', (Object? arguments) {
        final String package = '${(arguments as Map)['package']}';
        closed.add(package);
        return closeAnswer(package);
      });
    }
  }
}

void main() {
  late ClosingPhone phone;
  late LauncherStore store;

  Future<void> openThree() async {
    await store.open('com.termux');
    await store.open('com.slack');
    await store.open('com.whatsapp');
  }

  setUp(() async {
    phone = ClosingPhone()..install();
    DVDeviceStorage.useAdapters(DVMemoryFileStorageAdapter());
    store = LauncherStore();
    await store.start();
    await openThree();
  });

  tearDown(() {
    for (final String binding in _bindings) {
      DVNativeBridge.unregister(binding);
    }
    DVDeviceStorage.reset();
  });

  test('closing a recent app asks the phone to stop it, then drops its card', () async {
    expect(await store.closeRecentApp('com.slack'), '');
    expect(phone.closed, <String>['com.slack']);
    expect(store.current.recents, <String>['com.whatsapp', 'com.termux']);
  });

  test('a phone that raises an error keeps the card, and says so in plain words', () async {
    phone.closeAnswer = (String _) => throw StateError('SecurityException: not allowed');
    final String message = await store.closeRecentApp('com.slack');
    expect(message, 'Could not close Slack.');
    expect(store.current.recents, contains('com.slack'), reason: 'the app may still be running, so its card stays');
  });

  test('a phone that will not stop other apps (Android 14 and later) still clears the card and says why', () async {
    phone.closeAnswer = (String _) => false;
    final String message = await store.closeRecentApp('com.slack');
    expect(phone.closed, <String>['com.slack']);
    expect(store.current.recents, isNot(contains('com.slack')));
    expect(message, contains('Slack'));
    expect(message, contains('Android'), reason: 'the person is told the app was only taken off the list');
  });

  test('where no app can be closed (web preview, other platforms) the card is dropped as before', () async {
    DVNativeBridge.unregister('apps.closeApp');
    expect(await store.closeRecentApp('com.slack'), '');
    expect(store.current.recents, <String>['com.whatsapp', 'com.termux']);
  });

  test('clear all closes every app in the list and empties it', () async {
    expect(await store.closeAllRecentApps(), '');
    expect(phone.closed, unorderedEquals(<String>['com.whatsapp', 'com.slack', 'com.termux']));
    expect(store.current.recents, isEmpty);
  });

  test('clear all keeps the cards of the apps the phone could not close', () async {
    phone.closeAnswer = (String package) => package == 'com.slack' ? throw StateError('no') : true;
    final String message = await store.closeAllRecentApps();
    expect(store.current.recents, <String>['com.slack']);
    expect(message, 'Could not close Slack.');
  });

  test('the saved list matches after a failed close, so a restart does not bring back a closed app', () async {
    phone.closeAnswer = (String package) => package == 'com.slack' ? throw StateError('no') : true;
    await store.closeRecentApp('com.termux');
    await store.closeRecentApp('com.slack');
    final LauncherStore restarted = LauncherStore();
    await restarted.start();
    expect(restarted.current.recents, <String>['com.whatsapp', 'com.slack']);
  });
}
