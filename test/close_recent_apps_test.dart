// Closing an app in Dev Launcher's own Recents, the order it runs in, and what
// the person and the Recents settings screen are told.
//
// 0.1.20 asked Android to stop the app (killBackgroundProcesses) and dropped
// the card; on the owner's Tecno (Android 12, HiOS) the app kept running.
// Android cannot tell an app whether another app's process is still alive, so
// 0.1.21 also Force stops it through the app's info page when the opt-in
// Recents service is on and the setting allows it, and writes down what the
// phone said for each close (the Close test log).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dev_launcher/dartvel_client/dartvel_client.dart';
import 'package:dev_launcher/services/close_log.dart';
import 'package:dev_launcher/services/distribution.dart';
import 'package:dev_launcher/services/launcher_logic.dart';
import 'package:dev_launcher/services/launcher_store.dart';
import 'package:flutter/services.dart' show ByteData, StringCodec;
import 'package:flutter_test/flutter_test.dart';

const List<String> _bindings = <String>['apps.list', 'apps.icon', 'apps.open', 'apps.isDefaultLauncher', 'apps.defaultFor', 'apps.closeApp', 'apps.closeReport', 'apps.state', 'apps.homePressedAt'];

/// The phone: Android's answers to the close request, and the accessibility
/// service's answers over the home-app channel. [asked] lists, in order, every
/// close request and every question put to the activity.
class ClosingPhone {
  final List<String> asked = <String>[];
  bool serviceOn = true;
  List<String> foreground = <String>[];
  bool foregroundOff = false;

  /// What `apps.closeReport` answers for a package; throw to be the phone raising an error.
  Object? Function(String package) report = (String package) => <String, Object?>{
        'package': package,
        'sdk': 31,
        'manufacturer': 'TECNO',
        'brand': 'TECNO',
        'display': 'BF7n-12-GL',
        'permissionGranted': true,
        'requested': true,
        'installed': true,
        'stopped': false,
        'system': false,
      };

  /// What the service answers to `forceStop:<package>`.
  String Function(String package) forceStop = (String _) => 'stopped';

  void install() {
    const Map<String, String> installed = <String, String>{'com.termux': 'Termux', 'com.slack': 'Slack', 'com.whatsapp': 'WhatsApp'};
    DVNativeBridge.register('apps.list', (Object? _) => <Object?>[for (final MapEntry<String, String> app in installed.entries) <String, Object?>{'package': app.key, 'label': app.value}]);
    DVNativeBridge.register('apps.icon', (Object? _) => Uint8List.fromList(<int>[1, 2, 3]));
    DVNativeBridge.register('apps.open', (Object? _) => true);
    DVNativeBridge.register('apps.isDefaultLauncher', (Object? _) => true);
    DVNativeBridge.register('apps.defaultFor', (Object? _) => null);
    DVNativeBridge.register('apps.homePressedAt', (Object? _) => 0);
    DVNativeBridge.register('apps.closeApp', (Object? _) => true);
    DVNativeBridge.register('apps.closeReport', (Object? arguments) {
      final String package = '${(arguments as Map)['package']}';
      asked.add('closeReport:$package');
      return report(package);
    });
    DVNativeBridge.register('apps.state', (Object? arguments) => <String, Object?>{'installed': true, 'stopped': asked.any((String each) => each == 'forceStop:${(arguments as Map)['package']}'), 'system': false});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('dev.dartvel/home_app', (ByteData? message) async {
      final String question = const StringCodec().decodeMessage(message) ?? '';
      if (question == 'recentsService.isOn') return const StringCodec().encodeMessage(serviceOn ? 'true' : 'false');
      if (question == 'foreground.current') return const StringCodec().encodeMessage(foregroundOff ? 'off' : jsonEncode(foreground));
      if (question.startsWith('forceStop:')) {
        asked.add(question);
        return const StringCodec().encodeMessage(forceStop(question.substring('forceStop:'.length)));
      }
      return null;
    });
  }

  void uninstall() {
    for (final String binding in _bindings) {
      DVNativeBridge.unregister(binding);
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('dev.dartvel/home_app', null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
    store = LauncherStore(closeCheckDelay: Duration.zero);
    await store.start();
    await openThree();
  });

  tearDown(() {
    phone.uninstall();
    DVDeviceStorage.reset();
  });

  group('the order of a close', () {
    test('asks Android to stop the app, then Force stops it, then drops the card', () async {
      expect(await store.closeRecentApp('com.slack'), '');
      expect(phone.asked, <String>['closeReport:com.slack', 'forceStop:com.slack']);
      expect(store.current.recents, <String>['com.whatsapp', 'com.termux']);
      expect(store.current.closeLog.single.outcome, CloseOutcome.closed);
    });

    test('with the setting off, only Android is asked, and the person is told that is all', () async {
      await store.setOptions(store.current.layout.options.copyWith(forceStopApps: false));
      final String message = await store.closeRecentApp('com.slack');
      expect(phone.asked, <String>['closeReport:com.slack']);
      expect(message, startsWith('Asked Android to stop Slack'));
      expect(message, contains('Force stop apps when closing them is off'));
      expect(store.current.recents, isNot(contains('com.slack')), reason: 'the card goes either way');
      expect(store.current.closeLog.single.outcome, CloseOutcome.asked);
    });

    // The Google Play copy never presses Force stop in another app's settings through the accessibility
    // service: Play allows that API only for accessibility tools. It only asks Android, and says so.
    test('the Google Play copy never Force stops, even with the setting and the service on', () async {
      distribution = LauncherDistribution.play;
      addTearDown(() => distribution = builtFor);
      final String message = await store.closeRecentApp('com.slack');
      expect(phone.asked, <String>['closeReport:com.slack']);
      expect(message, contains('Force stop is not part of the Google Play version'));
      expect(store.current.recents, isNot(contains('com.slack')));
    });

    test('with the Recents service off, Force stop is not tried and the person is told how to turn it on', () async {
      phone.serviceOn = false;
      final String message = await store.closeRecentApp('com.slack');
      expect(phone.asked, <String>['closeReport:com.slack']);
      expect(message, contains('Turn on Dev Launcher Recents in Accessibility'));
    });

    test('where Android lets a home app stop only itself (14 and later), Force stop is what closes it', () async {
      phone.report = (String package) => <String, Object?>{'package': package, 'sdk': 34, 'permissionGranted': true, 'requested': false, 'skipped': 'Android 14 and later let an app stop only itself', 'stopped': false};
      expect(await store.closeRecentApp('com.slack'), '');
      expect(phone.asked, contains('forceStop:com.slack'));
    });

    test('an app the phone already has stopped is not Force stopped again', () async {
      phone.report = (String package) => <String, Object?>{'package': package, 'sdk': 31, 'permissionGranted': true, 'requested': true, 'stopped': true};
      expect(await store.closeRecentApp('com.slack'), '');
      expect(phone.asked, <String>['closeReport:com.slack']);
    });

    test('an app Force stop says was not running is closed', () async {
      phone.forceStop = (String _) => 'wasNotRunning';
      expect(await store.closeRecentApp('com.slack'), '');
      expect(store.current.closeLog.single.outcome, CloseOutcome.closed);
    });
  });

  group('when it does not work', () {
    test('Force stop finding no button leaves Android asked, the card gone, and the reason in words', () async {
      phone.forceStop = (String _) => 'buttonNotFound';
      final String message = await store.closeRecentApp('com.slack');
      expect(message, startsWith('Asked Android to stop Slack'));
      expect(message, contains('No Force stop button was found'));
      expect(store.current.recents, isNot(contains('com.slack')));
      expect(store.current.closeLog.single.outcome, CloseOutcome.asked);
    });

    test('a service that cannot read windows says what to do about it', () async {
      phone.forceStop = (String _) => 'noWindowAccess';
      expect(await store.closeRecentApp('com.slack'), contains('Turn Dev Launcher Recents off and on again'));
    });

    test('an error from Android does not stop Force stop: it is the way that does not depend on that call', () async {
      phone.report = (String _) => throw StateError('SecurityException: not allowed');
      expect(await store.closeRecentApp('com.slack'), '');
      expect(phone.asked, <String>['closeReport:com.slack', 'forceStop:com.slack']);
      expect(store.current.recents, isNot(contains('com.slack')));
    });

    test('a phone that raises an error, with nothing else that can stop the app, keeps the card and says so in plain words', () async {
      phone.serviceOn = false;
      phone.report = (String _) => throw StateError('SecurityException: not allowed');
      expect(await store.closeRecentApp('com.slack'), 'Could not close Slack.');
      expect(store.current.recents, contains('com.slack'), reason: 'the app may still be running');
      expect(store.current.closeLog.single.outcome, CloseOutcome.kept);
    });

    test('an error inside the report keeps the card too, when Force stop is not there to fall back on', () async {
      phone.serviceOn = false;
      phone.report = (String package) => <String, Object?>{'package': package, 'sdk': 31, 'permissionGranted': false, 'requested': false, 'error': 'SecurityException: Permission Denial'};
      expect(await store.closeRecentApp('com.slack'), 'Could not close Slack.');
      expect(store.current.recents, contains('com.slack'));
    });

    test('where no app can be closed (web preview, other platforms) the card is dropped as before', () async {
      DVNativeBridge.unregister('apps.closeApp');
      DVNativeBridge.unregister('apps.closeReport');
      expect(await store.closeRecentApp('com.slack'), '');
      expect(store.current.recents, <String>['com.whatsapp', 'com.termux']);
      expect(store.current.closeLog, isEmpty, reason: 'nothing was asked of a phone');
    });
  });

  group('clear all', () {
    test('closes every app in the list and empties it', () async {
      expect(await store.closeAllRecentApps(), '');
      expect(phone.asked.where((String each) => each.startsWith('forceStop:')), unorderedEquals(<String>['forceStop:com.whatsapp', 'forceStop:com.slack', 'forceStop:com.termux']));
      expect(store.current.recents, isEmpty);
    });

    test('keeps the cards of the apps nothing could stop', () async {
      phone.serviceOn = false;
      phone.report = (String package) => package == 'com.slack' ? throw StateError('no') : <String, Object?>{'package': package, 'sdk': 31, 'requested': true, 'stopped': false};
      expect(await store.closeAllRecentApps(), 'Could not close Slack.');
      expect(store.current.recents, <String>['com.slack']);
    });

    test('the saved list matches after a failed close, so a restart does not bring back a closed app', () async {
      phone.serviceOn = false;
      phone.report = (String package) => package == 'com.slack' ? throw StateError('no') : <String, Object?>{'package': package, 'sdk': 31, 'requested': true, 'stopped': false};
      await store.closeRecentApp('com.termux');
      await store.closeRecentApp('com.slack');
      final LauncherStore restarted = LauncherStore();
      await restarted.start();
      expect(restarted.current.recents, <String>['com.whatsapp', 'com.slack']);
    });
  });

  group('the Close test', () {
    test('keeps the last ten closes, newest first', () async {
      for (int round = 0; round < 12; round++) {
        await store.testClose(round.isEven ? 'com.slack' : 'com.termux');
      }
      expect(store.current.closeLog.length, closeLogSize);
      expect(store.current.closeLog.first.package, 'com.termux');
    });

    test('a test close does not take the card off the list', () async {
      expect(await store.testClose('com.slack'), 'Slack was closed.');
      expect(store.current.recents, contains('com.slack'));
      expect(phone.asked, contains('forceStop:com.slack'));
    });

    test('writes down the phone, the permission, the call, the foreground service and the Force stop', () async {
      phone.foreground = <String>['com.slack'];
      await store.testClose('com.slack');
      final String text = store.current.closeLog.single.lines.join('\n');
      expect(text, contains('Slack (com.slack)'));
      expect(text, contains('TECNO TECNO BF7n-12-GL, Android SDK 31'));
      expect(text, contains('KILL_BACKGROUND_PROCESSES granted: yes'));
      expect(text, contains('killBackgroundProcesses: called, no error'));
      expect(text, contains('shows a foreground-service notification: yes'));
      expect(text, contains('still running after the call: cannot tell'));
      expect(text, contains('force stop: stopped'));
      expect(text, contains('result: closed'));
    });

    test('says "cannot tell" when notification access is off, and shows the permission as missing when it is', () async {
      phone.foregroundOff = true;
      phone.serviceOn = false;
      phone.report = (String package) => <String, Object?>{'package': package, 'sdk': 31, 'permissionGranted': false, 'requested': false, 'error': 'SecurityException'};
      await store.testClose('com.slack');
      final String text = store.current.closeLog.single.lines.join('\n');
      expect(text, contains('shows a foreground-service notification: cannot tell (notification access is off)'));
      expect(text, contains('KILL_BACKGROUND_PROCESSES granted: no'));
      expect(text, contains('killBackgroundProcesses: error SecurityException'));
      expect(text, contains('result: not closed, card kept'));
    });

    test('shows the reason when Force stop was not tried', () async {
      phone.serviceOn = false;
      await store.testClose('com.slack');
      expect(store.current.closeLog.single.lines.join('\n'), contains('force stop: not tried (Turn on Dev Launcher Recents in Accessibility'));
    });
  });

  test('the force stop setting is on by default and survives a restart', () async {
    expect(store.current.layout.options.forceStopApps, isTrue);
    await store.setOptions(store.current.layout.options.copyWith(forceStopApps: false));
    final LauncherStore restarted = LauncherStore();
    await restarted.start();
    expect(restarted.current.layout.options.forceStopApps, isFalse);
  });
}
