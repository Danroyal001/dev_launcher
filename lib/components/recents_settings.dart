// Recents button settings and diagnostics. Two things live here:
//
// 1. The opt-in Recents service. Android gives the Recents button to the
//    phone's own Recents, never to a home app the person installed. An
//    accessibility service, turned on once by the person in Settings, can
//    notice the button and show Dev Launcher's Recents instead.
// 2. What the phone reports, live: every signal Dev Launcher received, and
//    when, so a press of Recents on this phone shows exactly what arrives.
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../dartvel_client/dartvel_client.dart';
import '../services/close_log.dart';
import '../services/launcher_logic.dart';
import '../services/launcher_store.dart';
import '../services/signal_log.dart';
import 'launcher_home.dart' show followStore;
import 'theme.dart';
import '../services/distribution.dart';

@DVFunctionalWidget()
Widget _recentsSettings(BuildContext context, {VoidCallback? onClose}) {
  followLauncherTheme(context, LauncherStore.instance.current.layout.options);
  void close() => onClose != null ? onClose() : DV.Navigation.back();
  final SignalLog log = SignalLog.instance;
  final DVSignal<List<DVHomeAppSignal>> signals = context.signal(log.signals);
  final DVSignal<bool?> serviceOn = context.signal<bool?>(null);
  final DVSignal<String> status = context.signal('');
  final DVSignal<bool> started = context.signal(false);
  final DVSignal<LauncherSnapshot> snapshot = context.signal(LauncherStore.instance.current);

  Future<void> readService() async {
    try {
      serviceOn.value = await DV.Platform.apps.isRecentsServiceOn;
    } on Object {
      serviceOn.value = false;
    }
  }

  if (!started.read()) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted || started.read()) return;
      started.value = true;
      followStore(context, snapshot);
      log.start();
      late final StreamSubscription<List<DVHomeAppSignal>> following;
      following = log.changes.listen((List<DVHomeAppSignal> next) {
        if (!context.mounted) {
          following.cancel();
          return;
        }
        signals.value = next;
        // Back from Accessibility settings: the service may be on now.
        if (next.isNotEmpty && next.last.name == 'focus' && next.last.detail == 'gained') readService();
      });
      readService();
    });
  }

  final Size size = MediaQuery.sizeOf(context);
  final ScreenKind kind = screenKindFor(width: size.width, height: size.height);
  final double side = kind == ScreenKind.watch ? roundSafeInset(size.shortestSide) : (kind == ScreenKind.tv ? 56 : 20);
  final List<DVHomeAppSignal> heard = signals.value;
  // Times count from the first thing the phone said (what Dev Launcher notes
  // itself before then has no time of its own).
  final int first = heard.where((DVHomeAppSignal signal) => signal.at != 0).firstOrNull?.at ?? 0;
  bool arrived(String name, [String? detail]) => heard.any((DVHomeAppSignal signal) => signal.name == name && (detail == null || signal.detail == detail));

  Widget link(String label, String hint, VoidCallback onTap, {Color? color, bool filled = false}) => DVText(label).modifier(
        (filled ? mono(size: 14, bold: true, color: LauncherColors.page).backgroundColor(LauncherColors.accent).rounded(10).paddingSymmetric(horizontal: 16, vertical: 12) : mono(size: 14, color: color).paddingSymmetric(horizontal: 8, vertical: 10))
            .minimumTapTarget(width: 48, height: 48)
            .tooltip(hint)
            .onTap(onTap),
      );
  Widget heading(String text) => DVText('// $text').modifier(mono(size: 13, color: LauncherColors.accent).semanticHeading(2));
  Widget say(String text, {Color? color}) => DVText(text).modifier(mono(size: 13, color: color));
  Widget check(String label, bool yes) => say('${yes ? '✓' : '·'} $label: ${yes ? 'arrived' : 'not seen yet'}', color: yes ? LauncherColors.accent : LauncherColors.muted);

  final bool? on = serviceOn.value;
  final Widget service = DVBox.list(<Widget>[
    heading('recents button'),
    say('Android gives the Recents button to the phone\'s own Recents, not to a home app you install. Dev Launcher\'s Recents always opens from the dock button and a swipe left on the home screen.'),
    say('To make the phone\'s Recents button open it too, turn on "Dev Launcher Recents" under Accessibility. It only notices the Recents button and which window opens. It does not read your screen or what you type. You can turn it off there at any time.'),
    say(on == null ? 'Checking…' : (on ? 'The Recents service is ON.' : 'The Recents service is off.'), color: on == true ? LauncherColors.accent : LauncherColors.muted),
    link(on == true ? 'Open Accessibility settings' : 'Turn on in Accessibility settings', 'Open the phone\'s Accessibility settings, where the Recents service is turned on or off', () async {
      try {
        await DV.Platform.apps.openRecentsServiceSettings();
        status.value = '';
      } on Object {
        status.value = 'This screen opens the phone\'s Accessibility settings on Android only.';
      }
    }, filled: on != true),
    if (status.value.isNotEmpty) DVText(status.value).modifier(mono(size: 13).backgroundColor(LauncherColors.surface).rounded(8).padding(10).semanticRole('status')),
  ], spacing: 10, crossAlign: DVCrossAlign.start);

  // Closing an app. Force stop is the one way that works for every app on
  // every Android version, and it needs the Recents accessibility service.
  final LauncherOptions options = snapshot.value.layout.options;
  final DVSignal<String> testing = context.signal('');
  final Widget closing = DVBox.list(<Widget>[
    heading('closing apps'),
    if (forceStopOffered) say('Closing an app in Recents first asks Android to stop it. Some apps start again, or cannot be stopped that way (music players, apps with a notification that stays). Force stop does what you do in Settings: it opens the app\'s info page, presses Force stop and OK for you, and comes back. Settings shows for a moment.'),
    if (!forceStopOffered) say('Closing an app asks Android to stop it. The Google Play version does not press Force stop for you.')
    else DVText('${options.forceStopApps ? '● on' : '○ off'}  Force stop apps when closing them').modifier(
      mono(size: 14, bold: options.forceStopApps, color: options.forceStopApps ? LauncherColors.accent : LauncherColors.text)
          .paddingSymmetric(horizontal: 8, vertical: 10)
          .minimumTapTarget(width: 48, height: 48)
          .semanticLabel('Force stop apps when closing them, ${options.forceStopApps ? 'on' : 'off'}')
          .tooltip('Press Force stop for you on the app\'s info page when you close an app in Recents')
          .onTap(() async => status.value = await LauncherStore.instance.setOptions(options.copyWith(forceStopApps: !options.forceStopApps))),
    ),
    if (forceStopOffered) say(on == true ? 'The Recents service is on, so Force stop can run.' : 'Force stop also needs the Recents service above to be on; it is not on now.', color: on == true ? LauncherColors.accent : LauncherColors.muted),
  ], spacing: 10, crossAlign: DVCrossAlign.start);

  final List<DVInstalledApp> testable = snapshot.value.recentApps.take(5).toList();
  final List<CloseAttempt> attempts = snapshot.value.closeLog;
  final CloseAttempt? lastAttempt = attempts.firstOrNull;
  final Widget closeTest = DVBox.list(<Widget>[
    heading('close test'),
    say('Closes an app for real, with the same steps as the X in Recents, and writes down what the phone said. The card stays. The last $closeLogSize closes are listed below, newest first.'),
    if (lastAttempt?.report case final DVAppCloseReport said)
      say('This phone: ${said.manufacturer} ${said.brand} ${said.display}, Android SDK ${said.sdkInt}.', color: LauncherColors.accent)
    else
      say('Run a test to see this phone\'s make, build and Android version here.', color: LauncherColors.muted),
    if (testable.isEmpty) say('Open an app from Dev Launcher first; it shows here to test.', color: LauncherColors.muted),
    for (final DVInstalledApp app in testable)
      link('test: close ${app.label}', 'Close ${app.label} now and record what the phone said', () async {
        testing.value = 'Closing ${app.label}...';
        testing.value = await LauncherStore.instance.testClose(app.packageName);
      }),
    if (testing.value.isNotEmpty) DVText(testing.value).modifier(mono(size: 13).backgroundColor(LauncherColors.surface).rounded(8).padding(10).semanticRole('status')),
    for (final CloseAttempt attempt in attempts)
      DVBox.list(<Widget>[for (final String line in attempt.lines) DVText(line).modifier(mono(size: 12))], spacing: 2, crossAlign: DVCrossAlign.start, modifier: DVModifier().backgroundColor(LauncherColors.surface).rounded(6).paddingSymmetric(horizontal: 10, vertical: 8)),
  ], spacing: 8, crossAlign: DVCrossAlign.start);

  // Which side of the dock the Recents button takes. "Follow device" puts it
  // where this phone's navigation bar has Recents.
  final RecentsSide chosen = snapshot.value.layout.recentsSide;
  final RecentsSide deviceSide = navBarStyleFor(snapshot.value.apps.map((DVInstalledApp app) => app.packageName)).recentsSide;
  Widget sideChoice(RecentsSide side, String name, String hint) {
    final bool picked = chosen == side;
    return DVText(picked ? '● $name' : '○ $name').modifier(
      mono(size: 14, bold: picked, color: picked ? LauncherColors.accent : LauncherColors.text)
          .paddingSymmetric(horizontal: 8, vertical: 10)
          .minimumTapTarget(width: 48, height: 48)
          .semanticLabel('Recents button: $name${picked ? ', selected' : ''}')
          .tooltip(hint)
          .onTap(() async => status.value = await LauncherStore.instance.setRecentsSide(side)),
    );
  }
  final Widget sideSetting = DVBox.list(<Widget>[
    heading('recents button side'),
    say('Where the Recents button sits in the dock. Follow device matches this phone''s navigation bar (here: ${deviceSide == RecentsSide.left ? 'left' : 'right'}).'),
    DVBox.wrapLine(<Widget>[
      sideChoice(RecentsSide.device, 'Follow device', 'Put Recents where this phone''s navigation bar has it'),
      sideChoice(RecentsSide.left, 'Left', 'Put Recents first in the dock'),
      sideChoice(RecentsSide.right, 'Right', 'Put Recents last in the dock'),
    ], spacing: 4),
  ], spacing: 10, crossAlign: DVCrossAlign.start);

  final Widget diagnostics = DVBox.list(<Widget>[
    heading('recents diagnostics'),
    say('Press the phone\'s Recents button (from here, from the home screen, from another app), then come back. Everything the phone told Dev Launcher is listed below, oldest first.'),
    check('Phone said "recentapps"', arrived('recents')),
    check('Recents service replaced the phone\'s Recents', arrived('recentsReplaced')),
    check('Recents service saw a window open', arrived('window')),
    check('Something covered Dev Launcher', arrived('focus', 'lost')),
    check('Dev Launcher paused', arrived('pause')),
    check('Leaving by a key or button', arrived('userLeaveHint')),
    check('Home pressed', arrived('home')),
    check('Back pressed', arrived('back')),
    check('Dev Launcher answered Back', arrived('backHandled')),
    DVBox.row(<Widget>[
      DVBox(say('${heard.length} signal${heard.length == 1 ? '' : 's'}', color: LauncherColors.muted), DVModifier().fill()),
      link('clear', 'Empty the list of signals', log.clear),
    ], spacing: 8, crossAlign: DVCrossAlign.center),
    for (final DVHomeAppSignal signal in heard)
      DVText('${sinceLabel(signal.at == 0 ? first : signal.at, first)}  ${describeSignal(signal.name, signal.detail)}').modifier(mono(size: 12).backgroundColor(LauncherColors.surface).rounded(6).paddingSymmetric(horizontal: 10, vertical: 6)),
  ], spacing: 8, crossAlign: DVCrossAlign.start);

  final Widget header = DVBox.row(<Widget>[
    link('‹ back', 'Back', close),
    DVBox(DVText('recents settings').modifier(mono(size: 14, color: LauncherColors.accent).paddingSymmetric(vertical: 10).maxLines(1).overflow(TextOverflow.ellipsis).semanticHeading(1)), DVModifier().fill()),
  ], spacing: 8, crossAlign: DVCrossAlign.center, modifier: DVModifier().paddingOnly(left: side, right: side, top: 4, bottom: 8));

  final Widget body = DVBox.list(<Widget>[sideSetting, service, closing, closeTest, diagnostics], spacing: 24, modifier: DVModifier().paddingOnly(left: side, right: side, top: 8, bottom: 12).maxWidth(760)).scrollable();
  return DVBox.list(<Widget>[header, DVBox(body, DVModifier().fill())], spacing: 0, modifier: DVModifier().backgroundColor(LauncherColors.page).height(size.height));
}
