// The privacy policy app stores link to: it opens at /privacy and says what
// stays on the phone, what is never sent, and every optional permission.
import 'package:dev_launcher/components/privacy_screen.dart';
import 'package:dev_launcher/dartvel_client/dartvel_client.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'updates_test.dart' show settle, startApp;

void main() {
  test('it names the maker, says nothing is sent, and covers each optional permission', () {
    final String text = privacySections.map(((String, String) part) => '${part.$1} ${part.$2}').join(' ');
    expect(text, contains('SigmaDev Digital'));
    expect(text, contains('info@sigmadev.digital'));
    expect(text, contains('does not send'));
    for (final String permission in <String>['contacts', 'notification', 'Accessibility']) {
      expect(text, contains(permission), reason: permission);
    }
  });

  test('it is the app\'s /privacy page', () => expect(DVRoutes.privacy.path, '/privacy'));

  testWidgets('it draws, with every part, at a phone width', (WidgetTester tester) async {
    await startApp(tester);
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: PrivacyScreen()));
    await settle(tester);
    expect(find.text('privacy'), findsOneWidget);
    expect(find.textContaining('does not send'), findsOneWidget);
    expect(find.text('// who makes it'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
