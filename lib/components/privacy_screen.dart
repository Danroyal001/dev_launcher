// The privacy policy, in the launcher's own look. App stores link to it at
// /privacy, so it reads the same on the phone and on the web, signed in or not.
import 'package:flutter/widgets.dart';

import '../dartvel_client/dartvel_client.dart';
import '../services/launcher_store.dart';
import 'theme.dart';

/// The policy, one (heading, text) pair per part. Public: a functional
/// widget's body may only name public things.
const List<(String, String)> privacySections = <(String, String)>[
  (
    'who makes it',
    'Dev Launcher is made by SigmaDev Digital (business name BN 8969161, Nigeria). Questions: info@sigmadev.digital.',
  ),
  (
    'no account, nothing sent',
    'Dev Launcher has no account and no sign-in, no adverts and no tracking. It does not send your apps, contacts, '
        'searches or settings anywhere.',
  ),
  (
    'what stays on your phone',
    'Your pinned apps, recent apps, hidden apps, settings and the app icons it has drawn are kept on your phone so the '
        'home screen opens quickly. Uninstalling Dev Launcher removes them.',
  ),
  (
    'your apps',
    'To draw the home screen, Dev Launcher asks Android for the list of installed apps and their icons. The list stays '
        'on your phone.',
  ),
  (
    'contacts (only if you turn it on)',
    'If you turn on contact search, Dev Launcher reads your contacts’ names and numbers on your phone to show them in '
        'search. They are not saved or sent anywhere. Turn it off, or take the permission away in Android’s settings, '
        'at any time.',
  ),
  (
    'notification counts (only if you turn it on)',
    'If you give Dev Launcher notification access, it counts each app’s notifications to show a number on its icon. '
        'It does not keep or send what the notifications say.',
  ),
  (
    'recents service (only if you turn it on)',
    'If you turn on Dev Launcher Recents in Android’s Accessibility settings, it watches for the Recents button so it '
        'can show Dev Launcher’s own Recents. It does not read or keep what is on your screen.',
  ),
  (
    'web search',
    'When you choose to search the web from the search box, your words go to the search engine your browser uses, '
        'under its own privacy policy.',
  ),
  (
    'updates',
    'The copy from Google Play is updated by Google Play. The copy from GitHub asks GitHub for the newest version; '
        'GitHub sees your IP address when it does.',
  ),
  (
    'the law',
    'We handle personal data under the Nigeria Data Protection Act 2023. Last updated 23 December 2026.',
  ),
];

@DVFunctionalWidget()
Widget _privacyScreen(BuildContext context, {VoidCallback? onClose}) {
  followLauncherTheme(context, LauncherStore.instance.current.layout.options);
  final Size size = MediaQuery.sizeOf(context);
  return DVBox(
    DVBox.list(<Widget>[
      DVText('privacy').modifier(mono(size: 18, bold: true, color: LauncherColors.accent).semanticHeading(1)),
      for (final (String heading, String text) in privacySections)
        DVBox.list(<Widget>[
          DVText('// $heading').modifier(mono(size: 13, color: LauncherColors.accent).semanticHeading(2)),
          DVText(text).modifier(mono(size: 14).maxWidth(720)),
        ], spacing: 6, crossAlign: DVCrossAlign.start),
    ], spacing: 18, crossAlign: DVCrossAlign.start, modifier: DVModifier().padding(20)).scrollable(),
    DVModifier().backgroundColor(LauncherColors.page).minHeight(size.height),
  );
}
