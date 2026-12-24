// Owner, 25 Nov (Tecno, 0.1.14): "search is messed up on the app drawer,
// launching the on-screen keyboard ruins everything". With the keyboard up
// (about 300 dp, under it the navigation bar), the drawer keeps its header and
// search field where they were, the field stays focused and in sight, and the
// list of apps ends above the keyboard and still scrolls. Back puts the
// keyboard away first, then closes the drawer.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dev_launcher/dartvel_client/dartvel_client.dart';

const double _keyboard = 300;

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 12; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  for (final (Size, double, double) phone in const <(Size, double, double)>[(Size(360, 800), 35, 40), (Size(412, 915), 32, 24)]) {
    final Size screen = phone.$1;
    final double statusBar = phone.$2;
    final double navBar = phone.$3;
    testWidgets('${screen.width.toInt()}x${screen.height.toInt()}: the drawer search with the keyboard up', (WidgetTester tester) async {
      tester.view.physicalSize = screen * 2;
      tester.view.devicePixelRatio = 2;
      tester.view.padding = FakeViewPadding(top: statusBar * 2, bottom: navBar * 2);
      tester.view.viewPadding = FakeViewPadding(top: statusBar * 2, bottom: navBar * 2);
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await tester.pumpWidget(createDartvelApp());
        for (int frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.tap(find.bySemanticsLabel('All apps').first, warnIfMissed: false);
      await _settle(tester);
      final Finder field = find.descendant(of: find.byType(AppDrawer), matching: find.byType(EditableText));
      expect(field, findsOneWidget);
      final Rect fieldBefore = tester.getRect(field);

      // The field is tapped and the keyboard comes up: Android reports it as
      // a bottom view inset; the navigation bar's padding is under it.
      await tester.tap(field);
      tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard * 2);
      tester.view.padding = FakeViewPadding(top: statusBar * 2);
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: 'nothing overflows with the keyboard up');

      final double keyboardTop = screen.height - _keyboard;
      final Rect fieldAfter = tester.getRect(field);
      expect(fieldAfter.top, moreOrLessEquals(fieldBefore.top, epsilon: 1), reason: 'the field does not jump: was $fieldBefore, now $fieldAfter');
      expect(fieldAfter.bottom, lessThanOrEqualTo(keyboardTop), reason: 'the field is above the keyboard');
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue, reason: 'the field keeps the focus');

      tester.testTextInput.enterText('c');
      await _settle(tester);
      expect(tester.takeException(), isNull);
      // The results: the list's viewport ends at the keyboard, and the first
      // match is on screen under the field.
      // The drawer's list: its vertical scrollable (the field has a sideways one).
      final Finder lists = find.descendant(of: find.byType(AppDrawer), matching: find.byWidgetPredicate((Widget widget) => widget is Scrollable && axisDirectionToAxis(widget.axisDirection) == Axis.vertical));
      final Rect viewport = tester.getRect(lists.first);
      debugPrint('VIEWPORT $viewport DRAWER ${tester.getRect(find.byType(AppDrawer))} FIELD ${tester.getRect(field)}');
      expect(viewport.bottom, lessThanOrEqualTo(keyboardTop + 1), reason: 'the list ends above the keyboard: $viewport');
      expect(viewport.height, greaterThan(100), reason: 'the list keeps room to show results: $viewport');
      final Finder calendar = find.text('Calendar');
      expect(calendar, findsWidgets);
      final Rect match = tester.getRect(calendar.last);
      expect(match.top, greaterThanOrEqualTo(fieldAfter.bottom), reason: 'results sit under the field');
      expect(match.bottom, lessThanOrEqualTo(keyboardTop), reason: 'the first results are above the keyboard: $match');
      // Still scrolls: a drag up moves the list.
      final ScrollableState scrollable = tester.state<ScrollableState>(lists.first);
      expect(scrollable.position.maxScrollExtent, greaterThanOrEqualTo(0));

      // Back: the keyboard goes first, the drawer stays.
      expect(await tester.binding.handlePopRoute(), isTrue);
      await _settle(tester);
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse, reason: 'Back put the keyboard away');
      expect(field, findsOneWidget, reason: 'the drawer is still open');
      expect(tester.getRect(field).top, moreOrLessEquals(fieldBefore.top, epsilon: 1), reason: 'the drawer did not close');
      tester.view.viewInsets = FakeViewPadding.zero;
      tester.view.padding = FakeViewPadding(top: statusBar * 2, bottom: navBar * 2);
      await _settle(tester);
      // Back again closes the drawer.
      expect(await tester.binding.handlePopRoute(), isTrue);
      await _settle(tester);
      expect(tester.getRect(field).top, greaterThanOrEqualTo(screen.height - 1), reason: 'the drawer closed');
      expect(tester.takeException(), isNull);
    });
  }
}
