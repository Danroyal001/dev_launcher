// What closing one app in Recents came to, kept so the owner can read it off
// the Recents settings screen without a computer: the phone, the permission,
// what Android answered, whether the app shows a foreground-service
// notification, and what Force stop did. Nothing here is sent anywhere.
import '../dartvel_client/dartvel_client.dart';

/// What the person is told the app's card came to.
enum CloseOutcome {
  /// The phone stopped the app (Force stop, or an app that was not running).
  closed,

  /// Android was asked to stop the app and cannot say whether it did (Force stop was not
  /// available); the card was taken off the list.
  asked,

  /// Nothing stopped the app and the card was taken off the list.
  onlyDropped,

  /// The phone raised an error: the app may still be running, so its card stays.
  kept,
}

/// How many attempts the screen keeps.
const int closeLogSize = 10;

String _yesNo(bool? value, {String unknown = 'cannot tell'}) => value == null ? unknown : (value ? 'yes' : 'no');

String _clock(DateTime at) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(at.hour)}:${two(at.minute)}:${two(at.second)}';
}

/// One attempt to close one app, with everything the phone said about it.
class const CloseAttempt({
  required final DateTime at,
  required final String package,
  required final String label,
  required final CloseOutcome outcome,
  final DVAppCloseReport? report,
  final String? reportError,
  final DVAppState? stateAfterKill,
  final bool? hasForegroundService,
  final DVForceStopResult? forceStop,
  final String? forceStopNote,
  final DVAppState? stateAfterForceStop,
}) {
  /// What the screen shows, one line each.
  List<String> get lines {
    final DVAppCloseReport? said = report;
    final List<String> out = <String>['${_clock(at)}  $label ($package)'];
    if (said != null) {
      out.add('phone: ${said.manufacturer} ${said.brand} ${said.display}, Android SDK ${said.sdkInt}');
      out.add('KILL_BACKGROUND_PROCESSES granted: ${_yesNo(said.permissionGranted)}');
      out.add('system app: ${_yesNo(said.isSystemApp)}; already force-stopped: ${_yesNo(said.wasStopped)}');
      if (said.requested) {
        out.add('killBackgroundProcesses: called, no error');
      } else if (said.error != null) {
        out.add('killBackgroundProcesses: error ${said.error}');
      } else {
        out.add('killBackgroundProcesses: not called (${said.skipped ?? 'no reason given'})');
      }
    } else {
      out.add('killBackgroundProcesses: ${reportError == null ? 'no answer from the phone' : 'error $reportError'}');
    }
    out.add('shows a foreground-service notification: ${_yesNo(hasForegroundService, unknown: 'cannot tell (notification access is off)')}');
    out.add('still running after the call: cannot tell (Android hides other apps\' processes from an app)');
    if (stateAfterKill != null) out.add('force-stopped flag 1.5 s after the call: ${_yesNo(stateAfterKill!.isStopped)} (a background kill does not set it)');
    if (forceStop != null) {
      out.add('force stop: ${forceStop!.name}${stateAfterForceStop == null ? '' : '; force-stopped flag after: ${_yesNo(stateAfterForceStop!.isStopped)}'}');
    } else {
      out.add('force stop: not tried (${forceStopNote ?? 'no reason given'})');
    }
    out.add(switch (outcome) {
      CloseOutcome.closed => 'result: closed',
      CloseOutcome.asked => 'result: Android asked, cannot confirm',
      CloseOutcome.onlyDropped => 'result: only taken off the list',
      CloseOutcome.kept => 'result: not closed, card kept',
    });
    return out;
  }
}

/// [log] with [attempt] first, at most [closeLogSize] long.
List<CloseAttempt> withAttempt(List<CloseAttempt> log, CloseAttempt attempt) => <CloseAttempt>[attempt, ...log].take(closeLogSize).toList();
