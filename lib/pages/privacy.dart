import 'package:flutter/widgets.dart';

import '../components/privacy_screen.dart';
import '../dartvel_client/dartvel_client.dart';

/// The privacy policy app stores link to.
@DVPage(
  title: 'Privacy',
  description: 'Dev Launcher has no account, no adverts and no tracking, and sends nothing about you anywhere. What it keeps on your phone, and the permissions you can turn on.',
)
Widget _privacyPage(BuildContext context) => const PrivacyScreen();
